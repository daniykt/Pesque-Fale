import '../domain/auth_result.dart';
import '../domain/resultado_sessao.dart';
import '../domain/usuario.dart';
import 'auth_repository_mock.dart';
import 'sessao_repository.dart';
import 'token_storage.dart';

class SessaoRepositoryMock implements SessaoRepository {
  SessaoRepositoryMock({required this.tokenStorage});

  final TokenStorage tokenStorage;

  @override
  Future<ResultadoSessao> restaurar() async {
    final token = await tokenStorage.readToken();
    if (token == null || token.isEmpty) return const SessaoAusente();

    return SessaoRestaurada(
      AuthResult(
        accessToken: token,
        usuario: token == AuthRepositoryMock.tokenAdmin
            ? const Usuario(
                id: 'mock-id',
                nome: 'Usuário Mock',
                email: 'admin@teste.com',
                onboardingConcluido: true,
                role: 'admin',
              )
            : const Usuario(
                id: 'mock-id',
                nome: 'Usuário Mock',
                email: 'mock@teste.com',
                onboardingConcluido: true,
              ),
      ),
    );
  }
}
