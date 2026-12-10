import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';
import 'package:pesque_fale_app/features/auth/data/auth_exceptions.dart';

void main() {
  const baseUrl = 'https://api.teste/v1';

  http.Request? ultima;

  AuthApiClient cliente(int status, [Object? corpo]) {
    return AuthApiClient(
      baseUrl: baseUrl,
      client: MockClient((request) async {
        ultima = request;
        return http.Response(
          corpo == null ? '' : jsonEncode(corpo),
          status,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  }

  setUp(() => ultima = null);

  group('login e cadastro', () {
    const usuario = {
      'id': 'u1',
      'nome': 'Fulano',
      'email': 'fulano@teste.com',
      'onboardingConcluido': true,
    };

    test('login devolve o refresh_token da API', () async {
      final result = await cliente(200, {
        'data': {
          'access_token': 'acesso',
          'refresh_token': 'renovacao',
          'usuario': usuario,
        },
      }).login(email: 'fulano@teste.com', senha: '123456');

      expect(result.refreshToken, 'renovacao');
    });

    test('cadastro sem refresh_token na resposta segue funcionando', () async {
      final result =
          await cliente(201, {
            'data': {'access_token': 'acesso', 'usuario': usuario},
          }).cadastrar(
            nome: 'Fulano',
            email: 'fulano@teste.com',
            senha: '123456',
            confirmarSenha: '123456',
          );

      expect(result.accessToken, 'acesso');
      expect(result.refreshToken, isNull);
    });
  });

  group('renovar', () {
    test(
      'envia o refresh_token sem Authorization e devolve o par novo',
      () async {
        final tokens = await cliente(200, {
          'data': {'access_token': 'acesso-2', 'refresh_token': 'renovacao-2'},
        }).renovar('renovacao-1');

        expect(ultima!.method, 'POST');
        expect(ultima!.url.toString(), '$baseUrl/auth/refresh');
        expect(ultima!.headers.containsKey('Authorization'), isFalse);
        expect(jsonDecode(ultima!.body), {'refresh_token': 'renovacao-1'});
        expect(tokens.accessToken, 'acesso-2');
        expect(tokens.refreshToken, 'renovacao-2');
      },
    );

    test('401 vira SessaoInvalidaException', () {
      expect(
        cliente(401, {
          'error': 'REFRESH_TOKEN_INVALIDO',
          'message': 'Sua sessão expirou. Entre de novo.',
        }).renovar('usado'),
        throwsA(isA<SessaoInvalidaException>()),
      );
    });

    test('400 vira SessaoInvalidaException', () {
      expect(
        cliente(400, {'error': 'VALIDATION_ERROR'}).renovar('x'),
        throwsA(isA<SessaoInvalidaException>()),
      );
    });

    test('500 vira InternalServerException, sem invalidar a sessão', () {
      expect(
        cliente(500, {'error': 'INTERNAL_ERROR'}).renovar('x'),
        throwsA(isA<InternalServerException>()),
      );
    });

    test('200 sem o par completo vira InternalServerException', () {
      expect(
        cliente(200, {
          'data': {'access_token': 'acesso-2'},
        }).renovar('x'),
        throwsA(isA<InternalServerException>()),
      );
    });

    test('falha de rede vira NetworkException', () {
      final api = AuthApiClient(
        baseUrl: baseUrl,
        client: MockClient((_) async => throw http.ClientException('sem rede')),
      );

      expect(api.renovar('x'), throwsA(isA<NetworkException>()));
    });
  });

  group('logout', () {
    test('envia o refresh_token para /auth/logout', () async {
      await cliente(204).logout('renovacao');

      expect(ultima!.method, 'POST');
      expect(ultima!.url.toString(), '$baseUrl/auth/logout');
      expect(ultima!.headers.containsKey('Authorization'), isFalse);
      expect(jsonDecode(ultima!.body), {'refresh_token': 'renovacao'});
    });

    test('erro do servidor vira InternalServerException', () {
      expect(
        cliente(500, {'error': 'INTERNAL_ERROR'}).logout('renovacao'),
        throwsA(isA<InternalServerException>()),
      );
    });
  });
}
