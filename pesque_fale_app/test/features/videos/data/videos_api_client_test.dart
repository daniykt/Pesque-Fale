import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/videos/data/videos_api_client.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';

import '../../auth/support/fake_token_storage.dart';
import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  VideosApiClient clienteCom(http.Response resposta) => VideosApiClient(
    baseUrl: 'https://api.teste/v1',
    tokenStorage: FakeTokenStorage('token'),
    client: MockClient((_) async => resposta),
  );

  http.Response erro(int status, String code, [String? message]) =>
      http.Response(
        jsonEncode({'error': code, 'message': ?message}),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  test('pedido de assinatura passa pelo ClienteAutenticado', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = VideosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(
          jsonEncode({
            'data': {'publicId': 'p'},
          }),
          201,
        ),
      ),
    );

    final json = await cliente.assinar(tamanho: 1234);

    expect(json, {
      'data': {'publicId': 'p'},
    });
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.method, 'POST');
      expect(
        r.url.toString(),
        'https://api.teste/v1/publicacoes/videos/assinatura',
      );
      expect(jsonDecode(r.body), {'tamanho': 1234});
    }
  });

  test('criação da publicação passa pelo ClienteAutenticado', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = VideosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(
          jsonEncode({
            'data': {'id': 'v1'},
          }),
          201,
        ),
      ),
    );

    await cliente.publicar({'videoUrl': 'https://v.mp4'});

    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    expect(sessao.requisicoes.last.url.path, '/v1/publicacoes');
    expect(jsonDecode(sessao.requisicoes.last.body), {
      'videoUrl': 'https://v.mp4',
    });
  });

  test('lista pede tipo=video com a paginação', () async {
    late http.Request enviada;
    final cliente = VideosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: FakeTokenStorage('token'),
      client: MockClient((r) async {
        enviada = r;
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    await cliente.listar(pagina: 2, porPagina: 5);

    expect(enviada.method, 'GET');
    expect(enviada.url.path, '/v1/publicacoes');
    expect(enviada.url.queryParameters, {
      'tipo': 'video',
      'pagina': '2',
      'porPagina': '5',
    });
    expect(enviada.headers['Authorization'], 'Bearer token');
  });

  group('erros da API', () {
    Future<VideosException> capturar(http.Response resposta) async {
      try {
        await clienteCom(resposta).assinar(tamanho: 1);
      } on VideosException catch (e) {
        return e;
      }
      fail('deveria lançar VideosException');
    }

    test('limite diário usa a mensagem da API', () async {
      final e = await capturar(
        erro(
          409,
          'LIMITE_VIDEOS_DIARIO',
          'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
        ),
      );
      expect(e, isA<LimiteVideosException>());
      expect(
        e.mensagem,
        'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
      );
    });

    test('limite mensal sem mensagem usa a padrão', () async {
      final e = await capturar(erro(409, 'LIMITE_VIDEOS_MENSAL'));
      expect(e, isA<LimiteVideosException>());
      expect(
        e.mensagem,
        'Os vídeos estão temporariamente indisponíveis. Tente de novo mais tarde.',
      );
    });

    test(
      'vídeo grande, longo ou inválido vira VideoRecusadoException',
      () async {
        final casos = {
          'VIDEO_MUITO_GRANDE': 'O vídeo deve ter no máximo 100 MB.',
          'VIDEO_MUITO_LONGO': 'O vídeo deve ter no máximo 30 segundos.',
          'VIDEO_INVALIDO': 'Vídeo não encontrado. Envie o vídeo de novo.',
          'FORBIDDEN': 'Este vídeo pertence a outra pessoa.',
        };
        for (final c in casos.entries) {
          final e = await capturar(erro(422, c.key, c.value));
          expect(e, isA<VideoRecusadoException>(), reason: c.key);
          expect(e.mensagem, c.value);
        }
      },
    );

    test('VALIDATION_ERROR mostra o detalhe do campo', () async {
      final e = await capturar(
        http.Response(
          jsonEncode({
            'error': 'VALIDATION_ERROR',
            'message': 'Dados inválidos.',
            'details': [
              {
                'field': 'videoUrl',
                'message': 'Envie uma foto ou um vídeo, não os dois.',
              },
            ],
          }),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      expect(e, isA<VideoRecusadoException>());
      expect(e.mensagem, 'Envie uma foto ou um vídeo, não os dois.');
    });

    test('vídeo já publicado', () async {
      final e = await capturar(
        erro(409, 'VIDEO_JA_PUBLICADO', 'Este vídeo já foi publicado.'),
      );
      expect(e, isA<VideoJaPublicadoException>());
    });

    test('503 vira VideosIndisponiveisException', () async {
      for (final code in ['VIDEOS_INDISPONIVEIS', 'VIDEO_NAO_CONFERIDO']) {
        final e = await capturar(
          erro(503, code, 'Tente de novo em instantes.'),
        );
        expect(e, isA<VideosIndisponiveisException>(), reason: code);
        expect(e.mensagem, 'Tente de novo em instantes.');
      }
    });

    test('500 não mostra a mensagem do servidor', () async {
      final e = await capturar(erro(500, 'INTERNAL_ERROR', 'detalhe interno'));
      expect(e.runtimeType, VideosException);
      expect(e.mensagem, 'Erro no servidor. Tente novamente.');
    });

    test('corpo que não é JSON vira erro genérico', () async {
      final e = await capturar(http.Response('<html>', 502));
      expect(e.mensagem, 'Erro no servidor. Tente novamente.');
    });

    test('falha de rede vira SemConexaoVideosException', () async {
      final cliente = VideosApiClient(
        baseUrl: 'https://api.teste/v1',
        tokenStorage: FakeTokenStorage('token'),
        client: MockClient((_) async => throw http.ClientException('caiu')),
      );
      expect(
        () => cliente.listar(pagina: 1, porPagina: 10),
        throwsA(isA<SemConexaoVideosException>()),
      );
    });
  });
}
