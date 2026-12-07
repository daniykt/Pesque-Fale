import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository_http.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';

import '../support/fake_token_storage.dart';

const _baseUrl = 'http://test.local/v1';
final _agora = DateTime.utc(2026, 12, 7, 12);

String _jwt(Map<String, dynamic> payload) {
  String parte(Object valor) =>
      base64Url.encode(utf8.encode(jsonEncode(valor))).replaceAll('=', '');
  return '${parte({'alg': 'HS256', 'typ': 'JWT'})}.${parte(payload)}.assinatura';
}

int _segundos(DateTime data) => data.millisecondsSinceEpoch ~/ 1000;

final _tokenValido = _jwt({
  'id': 'user-1',
  'exp': _segundos(_agora.add(const Duration(hours: 1))),
});

http.Response _json(Object corpo, int status) => http.Response(
  jsonEncode(corpo),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late FakeTokenStorage storage;
  late List<http.Request> requisicoes;

  SessaoRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    return SessaoRepositoryHttp(
      apiClient: AuthApiClient(
        baseUrl: _baseUrl,
        client: MockClient((request) {
          requisicoes.add(request);
          return responder(request);
        }),
      ),
      tokenStorage: storage,
      agora: () => _agora,
    );
  }

  setUp(() => requisicoes = []);

  test('sem token salvo devolve sessão ausente sem chamar a API', () async {
    storage = FakeTokenStorage();

    final resultado = await repositorio(
      (_) async => _json({}, 200),
    ).restaurar();

    expect(resultado, isA<SessaoAusente>());
    expect(requisicoes, isEmpty);
  });

  test('token vencido pelo exp é apagado sem chamar a API', () async {
    storage = FakeTokenStorage(
      _jwt({'id': 'user-1', 'exp': _segundos(_agora)}),
    );

    final resultado = await repositorio(
      (_) async => _json({}, 200),
    ).restaurar();

    expect(resultado, isA<SessaoExpirada>());
    expect(storage.token, isNull);
    expect(requisicoes, isEmpty);
  });

  test('token válido busca /usuarios/me e restaura a sessão', () async {
    storage = FakeTokenStorage(_tokenValido);

    final resultado = await repositorio(
      (_) async => _json({
        'data': {
          'id': 'user-1',
          'nome': 'Ana',
          'email': 'ana@teste.com',
          'onboardingConcluido': true,
        },
      }, 200),
    ).restaurar();

    expect(requisicoes.single.method, 'GET');
    expect(requisicoes.single.url.toString(), '$_baseUrl/usuarios/me');
    expect(requisicoes.single.headers['Authorization'], 'Bearer $_tokenValido');
    final restaurada = resultado as SessaoRestaurada;
    expect(restaurada.authResult.accessToken, _tokenValido);
    expect(restaurada.authResult.usuario.id, 'user-1');
    expect(restaurada.authResult.usuario.onboardingConcluido, isTrue);
    expect(storage.token, _tokenValido);
  });

  test('token sem exp legível é validado pela API', () async {
    storage = FakeTokenStorage('token-opaco');

    final resultado = await repositorio(
      (_) async => _json({
        'data': {'id': 'user-1', 'nome': 'Ana', 'onboardingConcluido': true},
      }, 200),
    ).restaurar();

    expect(resultado, isA<SessaoRestaurada>());
    expect(requisicoes, hasLength(1));
  });

  for (final status in [401, 404]) {
    test('resposta $status apaga o token e devolve sessão expirada', () async {
      storage = FakeTokenStorage(_tokenValido);

      final resultado = await repositorio(
        (_) async => _json({'error': 'TOKEN_INVALIDO'}, status),
      ).restaurar();

      expect(resultado, isA<SessaoExpirada>());
      expect(storage.token, isNull);
    });
  }

  test('falha de rede mantém o token e devolve sem conexão', () async {
    storage = FakeTokenStorage(_tokenValido);

    final resultado = await repositorio(
      (_) async => throw http.ClientException('sem rede'),
    ).restaurar();

    expect(resultado, isA<SessaoSemConexao>());
    expect(storage.token, _tokenValido);
    expect(storage.limpezas, 0);
  });

  test('erro do servidor mantém o token e devolve sem conexão', () async {
    storage = FakeTokenStorage(_tokenValido);

    final resultado = await repositorio(
      (_) async => http.Response('<html>Bad Gateway</html>', 502),
    ).restaurar();

    expect(resultado, isA<SessaoSemConexao>());
    expect(storage.token, _tokenValido);
  });

  test('resposta 200 sem data mantém o token e devolve sem conexão', () async {
    storage = FakeTokenStorage(_tokenValido);

    final resultado = await repositorio(
      (_) async => http.Response('ok', 200),
    ).restaurar();

    expect(resultado, isA<SessaoSemConexao>());
    expect(storage.token, _tokenValido);
  });
}
