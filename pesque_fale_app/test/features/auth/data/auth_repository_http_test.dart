import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository_http.dart';

import '../support/fake_token_storage.dart';

void main() {
  const baseUrl = 'https://api.teste/v1';
  const usuario = {
    'id': 'u1',
    'nome': 'Fulano',
    'email': 'fulano@teste.com',
    'onboardingConcluido': true,
  };

  late FakeTokenStorage storage;
  late List<http.Request> requisicoes;

  AuthRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    return AuthRepositoryHttp(
      apiClient: AuthApiClient(
        baseUrl: baseUrl,
        client: MockClient((request) {
          requisicoes.add(request);
          return responder(request);
        }),
      ),
      tokenStorage: storage,
    );
  }

  http.Response resposta(int status, Object corpo) => http.Response(
    jsonEncode(corpo),
    status,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );

  setUp(() {
    storage = FakeTokenStorage();
    requisicoes = [];
  });

  group('login e cadastro', () {
    test('login guarda o access e o refresh token', () async {
      final repo = repositorio(
        (_) async => resposta(200, {
          'data': {
            'access_token': 'acesso',
            'refresh_token': 'renovacao',
            'usuario': usuario,
          },
        }),
      );

      await repo.login(email: 'fulano@teste.com', senha: '123456');

      expect(storage.token, 'acesso');
      expect(storage.refreshToken, 'renovacao');
    });

    test('cadastro guarda o access e o refresh token', () async {
      final repo = repositorio(
        (_) async => resposta(201, {
          'data': {
            'access_token': 'acesso',
            'refresh_token': 'renovacao',
            'usuario': usuario,
          },
        }),
      );

      await repo.cadastrar(
        nome: 'Fulano',
        email: 'fulano@teste.com',
        senha: '123456',
        confirmarSenha: '123456',
      );

      expect(storage.token, 'acesso');
      expect(storage.refreshToken, 'renovacao');
    });

    test('login sem refresh_token apaga o refresh de outra conta', () async {
      storage = FakeTokenStorage('acesso-conta-a', 'refresh-conta-a');
      final repo = repositorio(
        (_) async => resposta(200, {
          'data': {'access_token': 'acesso-conta-b', 'usuario': usuario},
        }),
      );

      await repo.login(email: 'b@teste.com', senha: '123456');

      expect(storage.token, 'acesso-conta-b');
      expect(storage.refreshToken, isNull);
    });

    test('login com erro não mexe nos tokens guardados', () async {
      storage = FakeTokenStorage('acesso', 'renovacao');
      final repo = repositorio(
        (_) async => resposta(401, {'error': 'CREDENCIAIS_INVALIDAS'}),
      );

      await expectLater(
        repo.login(email: 'fulano@teste.com', senha: 'errada'),
        throwsA(anything),
      );
      expect(storage.token, 'acesso');
      expect(storage.refreshToken, 'renovacao');
    });
  });

  group('logout', () {
    test('apaga os tokens locais e revoga o refresh no servidor', () async {
      storage = FakeTokenStorage('acesso', 'renovacao');
      final repo = repositorio((_) async => http.Response('', 204));

      await repo.logout();
      await pumpEventQueue();

      expect(storage.token, isNull);
      expect(storage.refreshToken, isNull);
      expect(requisicoes, hasLength(1));
      expect(requisicoes.single.url.toString(), '$baseUrl/auth/logout');
      expect(jsonDecode(requisicoes.single.body), {
        'refresh_token': 'renovacao',
      });
    });

    test('falha no servidor não impede o logout local', () async {
      storage = FakeTokenStorage('acesso', 'renovacao');
      final repo = repositorio(
        (_) async => resposta(500, {'error': 'INTERNAL_ERROR'}),
      );

      await repo.logout();
      await pumpEventQueue();

      expect(storage.token, isNull);
      expect(storage.refreshToken, isNull);
    });

    test('sem rede, o logout local acontece mesmo assim', () async {
      storage = FakeTokenStorage('acesso', 'renovacao');
      final repo = repositorio((_) async => throw http.ClientException('x'));

      await repo.logout();
      await pumpEventQueue();

      expect(storage.token, isNull);
      expect(storage.refreshToken, isNull);
    });

    test('não espera a resposta do servidor para concluir', () async {
      storage = FakeTokenStorage('acesso', 'renovacao');
      final servidor = Completer<http.Response>();
      final repo = repositorio((_) => servidor.future);

      await repo.logout();

      expect(storage.token, isNull);
      expect(storage.refreshToken, isNull);
      await pumpEventQueue();
      expect(requisicoes, hasLength(1));
      expect(servidor.isCompleted, isFalse);
      servidor.complete(http.Response('', 204));
    });

    test('sem refresh guardado, não chama o servidor', () async {
      storage = FakeTokenStorage('acesso');
      final repo = repositorio((_) async => http.Response('', 204));

      await repo.logout();
      await pumpEventQueue();

      expect(storage.token, isNull);
      expect(requisicoes, isEmpty);
    });
  });
}
