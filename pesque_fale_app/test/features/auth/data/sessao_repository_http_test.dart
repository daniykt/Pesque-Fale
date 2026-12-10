import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository_http.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';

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

  late RenovadorSessao renovador;

  SessaoRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    final apiClient = AuthApiClient(
      baseUrl: _baseUrl,
      client: MockClient((request) {
        requisicoes.add(request);
        return responder(request);
      }),
    );
    renovador = RenovadorSessao(
      apiClient: apiClient,
      tokenStorage: storage,
      agora: () => _agora,
    );
    return SessaoRepositoryHttp(
      apiClient: apiClient,
      tokenStorage: storage,
      renovador: renovador,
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

  group('com refresh token', () {
    final tokenVencido = _jwt({'id': 'user-1', 'exp': _segundos(_agora)});
    final tokenNovo = _jwt({
      'id': 'user-1',
      'exp': _segundos(_agora.add(const Duration(hours: 24))),
    });
    final usuario = _json({
      'data': {'id': 'user-1', 'nome': 'Ana', 'onboardingConcluido': true},
    }, 200);
    final parNovo = _json({
      'data': {'access_token': tokenNovo, 'refresh_token': 'refresh-2'},
    }, 200);
    final refreshRecusado = _json({
      'error': 'REFRESH_TOKEN_INVALIDO',
      'message': 'Sua sessão expirou. Entre de novo.',
    }, 401);
    final meRecusado = _json({'error': 'TOKEN_INVALIDO'}, 401);

    bool ehRefresh(http.Request r) => r.url.path.endsWith('/auth/refresh');
    List<String> rotas() => [for (final r in requisicoes) r.url.path];

    test('token vencido renova, busca o usuário e restaura a sessão', () async {
      storage = FakeTokenStorage(tokenVencido, 'refresh-1');

      final resultado = await repositorio(
        (r) async => ehRefresh(r) ? parNovo : usuario,
      ).restaurar();

      expect(rotas(), ['/v1/auth/refresh', '/v1/usuarios/me']);
      expect(requisicoes.first.body, contains('"refresh_token":"refresh-1"'));
      expect(requisicoes.last.headers['Authorization'], 'Bearer $tokenNovo');
      final restaurada = resultado as SessaoRestaurada;
      expect(restaurada.authResult.accessToken, tokenNovo);
      expect(storage.token, tokenNovo);
      expect(storage.refreshToken, 'refresh-2');
    });

    test('token vencido sem refresh devolve sessão expirada', () async {
      storage = FakeTokenStorage(tokenVencido);

      final resultado = await repositorio((_) async => usuario).restaurar();

      expect(resultado, isA<SessaoExpirada>());
      expect(requisicoes, isEmpty);
      expect(storage.token, isNull);
    });

    test('/usuarios/me com 401 renova uma vez e tenta de novo', () async {
      storage = FakeTokenStorage(_tokenValido, 'refresh-1');

      final resultado = await repositorio((r) async {
        if (ehRefresh(r)) return parNovo;
        return r.headers['Authorization'] == 'Bearer $tokenNovo'
            ? usuario
            : meRecusado;
      }).restaurar();

      expect(rotas(), [
        '/v1/usuarios/me',
        '/v1/auth/refresh',
        '/v1/usuarios/me',
      ]);
      expect((resultado as SessaoRestaurada).authResult.accessToken, tokenNovo);
      expect(storage.token, tokenNovo);
    });

    test(
      '/usuarios/me com 401 de novo depois de renovar devolve sessão expirada',
      () async {
        storage = FakeTokenStorage(_tokenValido, 'refresh-1');

        final resultado = await repositorio(
          (r) async => ehRefresh(r) ? parNovo : meRecusado,
        ).restaurar();

        expect(resultado, isA<SessaoExpirada>());
        expect(requisicoes.where(ehRefresh), hasLength(1));
        expect(requisicoes, hasLength(3));
        expect(storage.token, isNull);
        expect(storage.refreshToken, isNull);
      },
    );

    test(
      'token vencido renovado e recusado pelo /usuarios/me não renova de novo',
      () async {
        storage = FakeTokenStorage(tokenVencido, 'refresh-1');

        final resultado = await repositorio(
          (r) async => ehRefresh(r) ? parNovo : meRecusado,
        ).restaurar();

        expect(resultado, isA<SessaoExpirada>());
        expect(rotas(), ['/v1/auth/refresh', '/v1/usuarios/me']);
        expect(storage.token, isNull);
        expect(storage.refreshToken, isNull);
      },
    );

    test(
      'refresh recusado apaga os tokens e devolve sessão expirada',
      () async {
        storage = FakeTokenStorage(tokenVencido, 'refresh-1');

        final resultado = await repositorio(
          (r) async => ehRefresh(r) ? refreshRecusado : usuario,
        ).restaurar();

        expect(resultado, isA<SessaoExpirada>());
        expect(rotas(), ['/v1/auth/refresh']);
        expect(storage.token, isNull);
        expect(storage.refreshToken, isNull);
      },
    );

    final falhas = <(String, Future<http.Response> Function())>[
      ('sem rede', () async => throw http.ClientException('sem rede')),
      ('com 500', () async => _json({'error': 'INTERNAL_ERROR'}, 500)),
      ('com erro inesperado', () async => throw StateError('falha')),
    ];
    for (final (nome, falha) in falhas) {
      test('refresh $nome mantém os tokens e devolve sem conexão', () async {
        storage = FakeTokenStorage(tokenVencido, 'refresh-1');

        final resultado = await repositorio(
          (r) => ehRefresh(r) ? falha() : Future.value(usuario),
        ).restaurar();

        expect(resultado, isA<SessaoSemConexao>());
        expect(storage.token, tokenVencido);
        expect(storage.refreshToken, 'refresh-1');
        expect(storage.limpezas, 0);
      });
    }

    test(
      'sem rede no /usuarios/me depois de renovar guarda o par novo',
      () async {
        storage = FakeTokenStorage(tokenVencido, 'refresh-1');

        final resultado = await repositorio((r) async {
          if (ehRefresh(r)) return parNovo;
          throw http.ClientException('sem rede');
        }).restaurar();

        expect(resultado, isA<SessaoSemConexao>());
        expect(storage.token, tokenNovo);
        expect(storage.refreshToken, 'refresh-2');
      },
    );

    group('com AuthProvider', () {
      AuthProvider provider(SessaoRepositoryHttp sessao) => AuthProvider(
        repository: _AuthRepositoryNaoUsado(),
        sessaoRepository: sessao,
        renovador: renovador,
      );

      test('abrir com token vencido entra com o token renovado', () async {
        storage = FakeTokenStorage(tokenVencido, 'refresh-1');
        final auth = provider(
          repositorio((r) async => ehRefresh(r) ? parNovo : usuario),
        );

        await auth.restaurarSessao();

        expect(auth.estaLogado, isTrue);
        expect(auth.token, tokenNovo);
        expect(auth.consumirSessaoExpirada(), isFalse);
      });

      test(
        'refresh recusado na abertura não dispara o aviso de sessão expirada',
        () async {
          storage = FakeTokenStorage(tokenVencido, 'refresh-1');
          final auth = provider(
            repositorio((r) async => ehRefresh(r) ? refreshRecusado : usuario),
          );
          var notificacoes = 0;
          auth.addListener(() => notificacoes++);

          final resultado = await auth.restaurarSessao();

          expect(resultado, isA<SessaoExpirada>());
          expect(auth.estaLogado, isFalse);
          expect(auth.consumirSessaoExpirada(), isFalse);
          expect(notificacoes, 0);
        },
      );
    });
  });
}

class _AuthRepositoryNaoUsado implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
