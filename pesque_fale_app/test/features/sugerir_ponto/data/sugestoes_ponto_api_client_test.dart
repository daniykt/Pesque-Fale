import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_api_client.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';

import '../../auth/support/fake_token_storage.dart';
import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  late List<http.Request> requisicoes;

  SugestoesPontoApiClient cliente(http.Response Function() resposta) {
    requisicoes = [];
    return SugestoesPontoApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: FakeTokenStorage('token-1'),
      client: MockClient((request) async {
        requisicoes.add(request);
        return resposta();
      }),
    );
  }

  http.Response ok(Object corpo, [int status = 200]) =>
      http.Response(jsonEncode(corpo), status);

  http.Response erro(int status, String codigo, [Object? details]) =>
      http.Response(
        jsonEncode({
          'error': codigo,
          'message': 'Mensagem da API.',
          'details': ?details,
        }),
        status,
      );

  group('rotas', () {
    test('criar envia POST /sugestoes-ponto com o corpo e o token', () async {
      final api = cliente(
        () => ok({
          'data': {'id': 's1'},
        }, 201),
      );

      final resposta = await api.criar({'nome': 'Prainha'});

      expect(resposta, {'id': 's1'});
      final r = requisicoes.single;
      expect(r.method, 'POST');
      expect(r.url.toString(), 'https://api.teste/v1/sugestoes-ponto');
      expect(r.headers['Authorization'], 'Bearer token-1');
      expect(jsonDecode(r.body), {'nome': 'Prainha'});
    });

    test('listarMinhas envia a paginação e devolve data e meta', () async {
      final api = cliente(
        () => ok({
          'data': [],
          'meta': {'total': 0, 'pagina': 2, 'porPagina': 10},
        }),
      );

      final resposta = await api.listarMinhas(pagina: 2, porPagina: 10);

      expect(resposta['meta'], {'total': 0, 'pagina': 2, 'porPagina': 10});
      final r = requisicoes.single;
      expect(r.method, 'GET');
      expect(r.url.path, '/v1/sugestoes-ponto/minhas');
      expect(r.url.queryParameters, {'pagina': '2', 'porPagina': '10'});
    });

    test('listarParaModeracao envia o status e a paginação', () async {
      final api = cliente(() => ok({'data': [], 'meta': {}}));

      await api.listarParaModeracao(status: 'pendente', porPagina: 50);

      final r = requisicoes.single;
      expect(r.url.path, '/v1/sugestoes-ponto');
      expect(r.url.queryParameters, {
        'status': 'pendente',
        'pagina': '1',
        'porPagina': '50',
      });
    });

    test('aprovar envia POST /:id/aprovar com o id codificado', () async {
      final api = cliente(
        () => ok({
          'data': {'id': 'p1'},
        }, 201),
      );

      final ponto = await api.aprovar('a/b');

      expect(ponto, {'id': 'p1'});
      expect(requisicoes.single.method, 'POST');
      expect(
        requisicoes.single.url.toString(),
        'https://api.teste/v1/sugestoes-ponto/a%2Fb/aprovar',
      );
    });

    test('rejeitar envia o motivo quando houver e nada quando não', () async {
      final api = cliente(
        () => ok({
          'data': {'id': 's1'},
        }),
      );

      await api.rejeitar('s1', motivo: 'Já existe.');
      final comMotivo = requisicoes.single;
      await api.rejeitar('s1');

      expect(comMotivo.url.path, '/v1/sugestoes-ponto/s1/rejeitar');
      expect(jsonDecode(comMotivo.body), {'motivo': 'Já existe.'});
      expect(jsonDecode(requisicoes.last.body), <String, dynamic>{});
    });
  });

  group('erros', () {
    Future<Object?> falha(http.Response resposta) async {
      try {
        await cliente(() => resposta).criar({});
      } catch (e) {
        return e;
      }
      return null;
    }

    test('mapeia os códigos da API', () async {
      expect(
        await falha(erro(409, 'LIMITE_SUGESTOES_PENDENTES')),
        isA<LimiteSugestoesException>().having(
          (e) => e.message,
          'message',
          'Você já tem 5 sugestões em análise. Aguarde a resposta antes de enviar outra.',
        ),
      );
      expect(
        await falha(erro(409, 'SUGESTAO_JA_MODERADA')),
        isA<SugestaoJaModeradaException>(),
      );
      expect(
        await falha(erro(404, 'SUGESTAO_NAO_ENCONTRADA')),
        isA<SugestaoNaoEncontradaException>(),
      );
      expect(
        await falha(erro(403, 'SEM_PERMISSAO')),
        isA<SugestoesSemPermissaoException>(),
      );
      expect(
        await falha(erro(401, 'TOKEN_INVALIDO')),
        isA<SugestoesNaoAutenticadoException>(),
      );
      expect(
        await falha(erro(500, 'INTERNAL_ERROR')),
        isA<SugestoesErroServidorException>(),
      );
    });

    test('VALIDATION_ERROR usa a mensagem do primeiro campo', () async {
      final e = await falha(
        erro(400, 'VALIDATION_ERROR', [
          {
            'campo': 'fotoUrl',
            'mensagem': 'Envie a foto pelo app antes de sugerir o ponto.',
          },
        ]),
      );

      expect(
        e,
        isA<SugestaoValidationException>().having(
          (e) => e.message,
          'message',
          'Envie a foto pelo app antes de sugerir o ponto.',
        ),
      );
    });

    test('VALIDATION_ERROR sem details usa a mensagem geral', () async {
      final e = await falha(erro(400, 'VALIDATION_ERROR'));

      expect(
        e,
        isA<SugestaoValidationException>().having(
          (e) => e.message,
          'message',
          'Mensagem da API.',
        ),
      );
    });

    test('sem código conhecido usa o status HTTP', () async {
      expect(
        await falha(http.Response('<html>', 403)),
        isA<SugestoesSemPermissaoException>(),
      );
      expect(
        await falha(http.Response('', 404)),
        isA<SugestaoNaoEncontradaException>(),
      );
      expect(
        await falha(http.Response('[1]', 502)),
        isA<SugestoesErroServidorException>(),
      );
    });

    test('falha de rede vira SugestoesSemConexaoException', () async {
      final api = SugestoesPontoApiClient(
        baseUrl: 'https://api.teste/v1',
        tokenStorage: FakeTokenStorage('token-1'),
        client: MockClient((_) async => throw const SocketException('off')),
      );

      expect(
        () => api.listarMinhas(),
        throwsA(isA<SugestoesSemConexaoException>()),
      );
    });
  });

  test('401 renova a sessão e repete a aprovação', () async {
    final sessao = SessaoAutenticadaFalsa();
    final api = SugestoesPontoApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => ok({
          'data': {'id': 'p1'},
        }, 201),
      ),
    );

    final ponto = await api.aprovar('s1');

    expect(ponto, {'id': 'p1'});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.url.path, '/v1/sugestoes-ponto/s1/aprovar');
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
