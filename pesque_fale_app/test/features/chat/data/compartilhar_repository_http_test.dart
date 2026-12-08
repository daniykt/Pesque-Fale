import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/chat/data/compartilhar_repository_http.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_api_client.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';

import '../../auth/support/fake_token_storage.dart';

const _baseUrl = 'http://test.local/v1';

http.Response _json(Object corpo, int status) => http.Response(
  jsonEncode(corpo),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late List<http.Request> requisicoes;

  CompartilharRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    requisicoes = [];
    return CompartilharRepositoryHttp(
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

  Future<void> enviar(CompartilharRepositoryHttp repo) =>
      repo.enviarPublicacao(outroId: 'user-2', publicacaoId: 'pub-1');

  test('envia POST /chats/compartilhar com o token e os ids', () async {
    final repo = repositorio((_) async => _json({'data': {}}, 201));

    await enviar(repo);

    final req = requisicoes.single;
    expect(req.method, 'POST');
    expect(req.url.toString(), '$_baseUrl/chats/compartilhar');
    expect(req.headers['Authorization'], 'Bearer token-1');
    expect(jsonDecode(req.body), {
      'outroId': 'user-2',
      'publicacaoId': 'pub-1',
    });
  });

  test('403 SEM_MUTUAL_FOLLOW vira SemMutualFollowException', () async {
    final repo = repositorio(
      (_) async => _json({
        'error': 'SEM_MUTUAL_FOLLOW',
        'message': 'Vocês precisam se seguir.',
      }, 403),
    );

    await expectLater(enviar(repo), throwsA(isA<SemMutualFollowException>()));
  });

  test(
    '404 PUBLICACAO_NAO_ENCONTRADA vira PublicacaoNaoEncontradaException',
    () async {
      final repo = repositorio(
        (_) async => _json({
          'error': 'PUBLICACAO_NAO_ENCONTRADA',
          'message': 'Publicação não encontrada.',
        }, 404),
      );

      await expectLater(
        enviar(repo),
        throwsA(isA<PublicacaoNaoEncontradaException>()),
      );
    },
  );

  test(
    '404 sem o código da publicação (API antiga) não diz que ela sumiu',
    () async {
      final repo = repositorio((_) async => _json({'error': 'NOT_FOUND'}, 404));

      await expectLater(enviar(repo), throwsA(isA<InternalServerException>()));
    },
  );

  test('401 vira NaoAutenticadoException', () async {
    final repo = repositorio(
      (_) async => _json({'error': 'UNAUTHORIZED'}, 401),
    );

    await expectLater(enviar(repo), throwsA(isA<NaoAutenticadoException>()));
  });

  test('falha de rede vira NetworkException', () async {
    final repo = repositorio((_) async => throw http.ClientException('fora'));

    await expectLater(enviar(repo), throwsA(isA<NetworkException>()));
  });
}
