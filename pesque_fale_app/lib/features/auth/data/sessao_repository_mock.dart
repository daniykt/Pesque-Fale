import '../domain/auth_result.dart';
import '../domain/resultado_sessao.dart';
import '../domain/usuario.dart';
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
        usuario: const Usuario(
          id: 'mock-id',
          nome: 'Usuário Mock',
          email: 'mock@teste.com',
          onboardingConcluido: true,
        ),
      ),
    );
  }
}
