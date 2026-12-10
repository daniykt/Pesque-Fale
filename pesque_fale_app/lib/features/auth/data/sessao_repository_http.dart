import '../domain/auth_result.dart';
import '../domain/resultado_sessao.dart';
import 'auth_api_client.dart';
import 'auth_exceptions.dart';
import 'expiracao_jwt.dart';
import 'renovador_sessao.dart';
import 'sessao_repository.dart';
import 'token_storage.dart';

class SessaoRepositoryHttp implements SessaoRepository {
  SessaoRepositoryHttp({
    required this.apiClient,
    required this.tokenStorage,
    required this.renovador,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  final AuthApiClient apiClient;
  final TokenStorage tokenStorage;
  final RenovadorSessao renovador;
  final DateTime Function() _agora;

  @override
  Future<ResultadoSessao> restaurar() async {
    final token = await tokenStorage.readToken();
    if (token == null || token.isEmpty) return const SessaoAusente();

    try {
      if (_vencido(token)) {
        return await _buscarUsuario(
          await renovador.renovar(tokenRejeitado: token),
        );
      }
      try {
        return await _buscarUsuario(token);
      } on SessaoInvalidaException {
        return await _buscarUsuario(
          await renovador.renovar(tokenRejeitado: token),
        );
      }
    } on SessaoInvalidaException {
      await tokenStorage.clearTokens();
      return const SessaoExpirada();
    } catch (_) {
      return const SessaoSemConexao();
    }
  }

  Future<SessaoRestaurada> _buscarUsuario(String token) async {
    final usuario = await apiClient.buscarMe(token);
    return SessaoRestaurada(AuthResult(accessToken: token, usuario: usuario));
  }

  bool _vencido(String token) {
    final expiraEm = expiracaoDoJwt(token);
    return expiraEm != null && !_agora().toUtc().isBefore(expiraEm);
  }
}
