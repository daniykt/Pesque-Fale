import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/push/data/dispositivos_api_client.dart';
import 'package:pesque_fale_app/features/push/data/dispositivos_exceptions.dart';
import 'package:pesque_fale_app/features/push/data/dispositivos_repository_http.dart';

import '../../auth/support/api_refresh_falsa.dart';
import '../../auth/support/fake_token_storage.dart';

void main() {
  late List<http.Request> requisicoes;

  DispositivosRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    requisicoes = [];
    return DispositivosRepositoryHttp(
      apiClient: DispositivosApiClient(
        baseUrl: 'https://api.teste/v1',
        tokenStorage: FakeTokenStorage('acesso'),
        client: MockClient((request) {
          requisicoes.add(request);
          return responder(request);
        }),
      ),
    );
  }

  test('registrar faz PUT com o token e a plataforma android', () async {
    final repo = repositorio((_) async => http.Response('', 204));

    await repo.registrar('token-fcm');

    final r = requisicoes.single;
    expect(r.method, 'PUT');
    expect(r.url.toString(), 'https://api.teste/v1/usuarios/me/dispositivos');
    expect(r.headers['Authorization'], 'Bearer acesso');
    expect(r.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(r.body), {'token': 'token-fcm', 'plataforma': 'android'});
  });

  test('remover faz DELETE com o token no corpo', () async {
    final repo = repositorio((_) async => http.Response('', 204));

    await repo.remover('token-fcm');

    final r = requisicoes.single;
    expect(r.method, 'DELETE');
    expect(r.url.path, '/v1/usuarios/me/dispositivos');
    expect(jsonDecode(r.body), {'token': 'token-fcm'});
  });

  for (final status in [400, 401, 500, 503]) {
    test('resposta $status vira DispositivoPushException', () async {
      final repo = repositorio(
        (_) async => http.Response(jsonEncode({'error': 'X'}), status),
      );

      await expectLater(
        repo.registrar('token-fcm'),
        throwsA(
          isA<DispositivoPushException>().having(
            (e) => e.statusCode,
            'statusCode',
            status,
          ),
        ),
      );
    });
  }

  test('sem rede vira DispositivoPushException sem status', () async {
    final repo = repositorio(
      (_) async => throw const SocketException('sem rede'),
    );

    await expectLater(
      repo.remover('token-fcm'),
      throwsA(
        isA<DispositivoPushException>().having(
          (e) => e.statusCode,
          'statusCode',
          isNull,
        ),
      ),
    );
  });

  test('401 renova a sessão e repete o registro', () async {
    final api = ApiRefreshFalsa();
    final storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
    final enviados = <http.Request>[];
    final cliente = DispositivosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: storage,
      clienteAutenticado: ClienteAutenticado(
        renovador: RenovadorSessao(
          apiClient: api.apiClient,
          tokenStorage: storage,
        ),
      ),
      client: MockClient((request) async {
        enviados.add(request);
        if (request.headers['Authorization'] != 'Bearer acesso-novo') {
          return http.Response(jsonEncode({'error': 'TOKEN_INVALIDO'}), 401);
        }
        return http.Response('', 204);
      }),
    );

    await cliente.registrar(token: 'token-fcm', plataforma: 'android');

    expect(
      [for (final r in enviados) r.headers['Authorization']],
      ['Bearer acesso-velho', 'Bearer acesso-novo'],
    );
    expect(
      [for (final r in enviados) jsonDecode(r.body)['token']],
      ['token-fcm', 'token-fcm'],
    );
    expect(api.refreshEnviados, ['refresh-velho']);
  });
}
