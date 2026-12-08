import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_api_client.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/data/imagem_chat_repository_http.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';

import '../../auth/support/fake_token_storage.dart';

const _baseUrl = 'http://test.local/v1';

http.Response _json(Object corpo, int status) => http.Response(
  jsonEncode(corpo),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _mensagem = {
  'id': 'm1',
  'chatId': 'user-1_user-2',
  'userId': 'user-1',
  'nome': 'Ana',
  'texto': 'Enviou uma foto',
  'status': 'enviado',
  'tipo': 'imagem',
  'publicacao': null,
  'imagem': {
    'url': 'https://res.cloudinary.com/demo/image/upload/chat/f.jpg',
    'largura': 1600,
    'altura': 1200,
  },
  'criadoEm': '2026-12-07T10:00:00Z',
};

void main() {
  late List<http.Request> requisicoes;
  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

  ImagemChatRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    requisicoes = [];
    return ImagemChatRepositoryHttp(
      apiClient: ConversasApiClient(
        baseUrl: _baseUrl,
        tokenStorage: FakeTokenStorage('token-1'),
        client: MockClient((request) {
          requisicoes.add(request);
          return responder(request);
        }),
      ),
    );
  }

  Future<Mensagem> enviar(
    ImagemChatRepositoryHttp repo, {
    String nomeArquivo = 'foto.jpg',
  }) => repo.enviar(outroId: 'user-2', bytes: bytes, nomeArquivo: nomeArquivo);

  test('envia multipart para POST /chats/imagem com o token', () async {
    final repo = repositorio((_) async => _json({'data': _mensagem}, 201));

    await enviar(repo);

    final req = requisicoes.single;
    expect(req.method, 'POST');
    expect(req.url.toString(), '$_baseUrl/chats/imagem');
    expect(req.headers['Authorization'], 'Bearer token-1');
    expect(req.headers['content-type'], startsWith('multipart/form-data'));
    final corpo = latin1.decode(req.bodyBytes);
    expect(corpo, contains('name="outroId"\r\n\r\nuser-2'));
    expect(corpo, contains('name="imagem"; filename="foto.jpg"'));
    expect(corpo, contains('content-type: image/jpeg'));
  });

  test('png e webp vão com o tipo certo', () async {
    final repo = repositorio((_) async => _json({'data': _mensagem}, 201));

    await enviar(repo, nomeArquivo: 'foto.PNG');
    expect(latin1.decode(requisicoes.single.bodyBytes), contains('image/png'));

    final repoWebp = repositorio((_) async => _json({'data': _mensagem}, 201));
    await enviar(repoWebp, nomeArquivo: 'foto.webp');
    expect(latin1.decode(requisicoes.single.bodyBytes), contains('image/webp'));
  });

  test('devolve a mensagem de foto criada', () async {
    final repo = repositorio((_) async => _json({'data': _mensagem}, 201));

    final mensagem = await enviar(repo);

    expect(mensagem.id, 'm1');
    expect(mensagem.tipo, TipoMensagem.imagem);
    expect(mensagem.imagem!.largura, 1600);
  });

  test('413 vira FotoGrandeDemaisException', () async {
    final repo = repositorio(
      (_) async => _json({
        'error': 'ARQUIVO_MUITO_GRANDE',
        'message': 'Arquivo muito grande',
      }, 413),
    );

    await expectLater(
      enviar(repo),
      throwsA(
        isA<FotoGrandeDemaisException>().having(
          (e) => e.message,
          'message',
          'A foto deve ter no máximo 5 MB.',
        ),
      ),
    );
  });

  test('415 vira FormatoFotoNaoSuportadoException', () async {
    final repo = repositorio(
      (_) async => _json({
        'error': 'FORMATO_INVALIDO',
        'message': 'Formato inválido',
      }, 415),
    );

    await expectLater(
      enviar(repo),
      throwsA(
        isA<FormatoFotoNaoSuportadoException>().having(
          (e) => e.message,
          'message',
          'Formato não suportado. Use JPG, PNG ou WebP.',
        ),
      ),
    );
  });

  test('403 SEM_MUTUAL_FOLLOW vira SemMutualFollowException', () async {
    final repo = repositorio(
      (_) async => _json({
        'error': 'SEM_MUTUAL_FOLLOW',
        'message': 'Sem mutual follow',
      }, 403),
    );

    await expectLater(enviar(repo), throwsA(isA<SemMutualFollowException>()));
  });

  test('falha de rede vira NetworkException', () async {
    final repo = repositorio((_) async => throw http.ClientException('off'));

    await expectLater(enviar(repo), throwsA(isA<NetworkException>()));
  });
}
