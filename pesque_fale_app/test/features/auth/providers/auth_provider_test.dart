import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';

import '../support/api_refresh_falsa.dart';
import '../support/fake_token_storage.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async {
    return const AuthResult(
      accessToken: 'token',
      usuario: Usuario(
        id: '1',
        nome: 'Pescador',
        email: 'pescador@teste.com',
        onboardingConcluido: true,
      ),
    );
  }

  @override
  Future<void> logout() async {}
}

class _FakeSessaoRepository implements SessaoRepository {
  _FakeSessaoRepository(this.resultado);

  final ResultadoSessao resultado;

  @override
  Future<ResultadoSessao> restaurar() async => resultado;
}

void main() {
  group('AuthProvider sessão (estaLogado/token)', () {
    test('antes do login não está logado e não tem token', () {
      final provider = AuthProvider(repository: _FakeAuthRepository());

      expect(provider.estaLogado, isFalse);
      expect(provider.token, isNull);
    });

    test('login expõe o token da sessão; logout limpa', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      expect(provider.estaLogado, isTrue);
      expect(provider.token, 'token');

      await provider.signOut();

      expect(provider.estaLogado, isFalse);
      expect(provider.token, isNull);
    });
  });

  group('AuthProvider.atualizarUsuario', () {
    test('substitui o usuario compartilhado e notifica listeners', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      var notificado = false;
      provider.addListener(() => notificado = true);

      final atualizado = provider.usuario!.copyWith(
        nome: 'Novo Nome',
        bio: 'Bio nova',
      );
      provider.atualizarUsuario(atualizado);

      expect(provider.usuario?.nome, 'Novo Nome');
      expect(provider.usuario?.bio, 'Bio nova');
      expect(notificado, isTrue);
    });
  });

  group('AuthProvider.restaurarSessao', () {
    test('sessão restaurada deixa logado com token e usuário', () async {
      final provider = AuthProvider(
        repository: _FakeAuthRepository(),
        sessaoRepository: _FakeSessaoRepository(
          const SessaoRestaurada(
            AuthResult(
              accessToken: 'token-salvo',
              usuario: Usuario(
                id: '1',
                nome: 'Pescador',
                email: 'pescador@teste.com',
                onboardingConcluido: true,
              ),
            ),
          ),
        ),
      );
      var notificado = false;
      provider.addListener(() => notificado = true);

      final resultado = await provider.restaurarSessao();

      expect(resultado, isA<SessaoRestaurada>());
      expect(provider.estaLogado, isTrue);
      expect(provider.token, 'token-salvo');
      expect(provider.usuario?.id, '1');
      expect(notificado, isTrue);
    });

    for (final resultado in const <ResultadoSessao>[
      SessaoAusente(),
      SessaoExpirada(),
      SessaoSemConexao(),
    ]) {
      test('${resultado.runtimeType} mantém deslogado', () async {
        final provider = AuthProvider(
          repository: _FakeAuthRepository(),
          sessaoRepository: _FakeSessaoRepository(resultado),
        );

        expect(await provider.restaurarSessao(), same(resultado));
        expect(provider.estaLogado, isFalse);
        expect(provider.token, isNull);
      });
    }

    test('sem repositório de sessão devolve sessão ausente', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());

      expect(await provider.restaurarSessao(), isA<SessaoAusente>());
      expect(provider.estaLogado, isFalse);
    });
  });

  group('AuthProvider.atualizarToken', () {
    test('troca o token da sessão sem mudar a geração', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');
      final geracao = provider.geracaoSessao;
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      provider.atualizarToken('token-renovado');

      expect(provider.token, 'token-renovado');
      expect(provider.geracaoSessao, geracao);
      expect(provider.usuario?.id, '1');
      expect(notificacoes, 1);
    });

    test('mesmo token ou sem sessão não notifica', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      provider.atualizarToken('token');
      expect(provider.token, isNull);

      await provider.login(email: 'pescador@teste.com', senha: '123456');
      notificacoes = 0;
      provider.atualizarToken('token');

      expect(notificacoes, 0);
    });

    test('cada login começa uma geração nova', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());

      await provider.login(email: 'pescador@teste.com', senha: '123456');
      final primeira = provider.geracaoSessao;
      await provider.signOut();
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      expect(provider.geracaoSessao, greaterThan(primeira));
    });
  });

  group('AuthProvider.encerrarSessao', () {
    test('desloga e marca a sessão como expirada', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      provider.encerrarSessao();

      expect(provider.estaLogado, isFalse);
      expect(provider.token, isNull);
      expect(provider.sessaoExpirou, isTrue);
    });

    test('chamado várias vezes age uma vez só', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      provider
        ..encerrarSessao()
        ..encerrarSessao()
        ..encerrarSessao();

      expect(notificacoes, 1);
      expect(provider.consumirSessaoExpirada(), isTrue);
      expect(provider.consumirSessaoExpirada(), isFalse);
    });

    test('sem sessão não faz nada', () {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      provider.encerrarSessao();

      expect(notificacoes, 0);
      expect(provider.sessaoExpirou, isFalse);
    });

    test('novo login limpa a marca de sessão expirada', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');
      provider.encerrarSessao();

      await provider.login(email: 'pescador@teste.com', senha: '123456');

      expect(provider.sessaoExpirou, isFalse);
    });

    test('signOut não marca a sessão como expirada', () async {
      final provider = AuthProvider(repository: _FakeAuthRepository());
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      await provider.signOut();

      expect(provider.sessaoExpirou, isFalse);
    });
  });

  group('AuthProvider com RenovadorSessao', () {
    late ApiRefreshFalsa api;
    late FakeTokenStorage storage;
    late RenovadorSessao renovador;

    setUp(() {
      api = ApiRefreshFalsa();
      storage = FakeTokenStorage('token', 'refresh-velho');
      renovador = RenovadorSessao(
        apiClient: api.apiClient,
        tokenStorage: storage,
      );
    });

    test('renovação atualiza o token do provider', () async {
      final provider = AuthProvider(
        repository: _FakeAuthRepository(),
        renovador: renovador,
      );
      await provider.login(email: 'pescador@teste.com', senha: '123456');

      await renovador.renovar(tokenRejeitado: 'token');

      expect(provider.token, 'acesso-novo');
      expect(provider.estaLogado, isTrue);
    });

    test(
      'várias renovações recusadas ao mesmo tempo encerram uma vez',
      () async {
        final provider = AuthProvider(
          repository: _FakeAuthRepository(),
          renovador: renovador,
        );
        await provider.login(email: 'pescador@teste.com', senha: '123456');
        var notificacoes = 0;
        provider.addListener(() => notificacoes++);
        api.segurar = true;
        api.responder = (_) => ApiRefreshFalsa.recusado();

        final chamadas = [
          for (var i = 0; i < 3; i++)
            renovador
                .renovar(tokenRejeitado: 'token')
                .then((_) {}, onError: (_) {}),
        ];
        await pumpEventQueue();
        api.liberar();
        await Future.wait(chamadas);

        expect(provider.estaLogado, isFalse);
        expect(notificacoes, 1);
        expect(provider.consumirSessaoExpirada(), isTrue);
        expect(provider.consumirSessaoExpirada(), isFalse);
      },
    );

    test('dispose desliga o provider do renovador', () async {
      final provider = AuthProvider(
        repository: _FakeAuthRepository(),
        renovador: renovador,
      );

      provider.dispose();

      expect(renovador.aoRenovar, isNull);
      expect(renovador.aoEncerrar, isNull);
    });
  });
}
