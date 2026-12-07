import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';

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
}
