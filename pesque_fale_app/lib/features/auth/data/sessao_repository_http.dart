import 'dart:convert';

import '../domain/auth_result.dart';
import '../domain/resultado_sessao.dart';
import 'auth_api_client.dart';
import 'auth_exceptions.dart';
import 'sessao_repository.dart';
import 'token_storage.dart';

class SessaoRepositoryHttp implements SessaoRepository {
  SessaoRepositoryHttp({
    required this.apiClient,
    required this.tokenStorage,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  final AuthApiClient apiClient;
  final TokenStorage tokenStorage;
  final DateTime Function() _agora;

  @override
  Future<ResultadoSessao> restaurar() async {
    final token = await tokenStorage.readToken();
    if (token == null || token.isEmpty) return const SessaoAusente();

    if (_vencido(token)) {
      await tokenStorage.clearToken();
      return const SessaoExpirada();
    }

    try {
      final usuario = await apiClient.buscarMe(token);
      return SessaoRestaurada(AuthResult(accessToken: token, usuario: usuario));
    } on SessaoInvalidaException {
      await tokenStorage.clearToken();
      return const SessaoExpirada();
    } on AuthException {
      return const SessaoSemConexao();
    }
  }

  bool _vencido(String token) {
    final partes = token.split('.');
    if (partes.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
      );
      final exp = payload is Map<String, dynamic> ? payload['exp'] : null;
      if (exp is! num) return false;
      final expiraEm = DateTime.fromMillisecondsSinceEpoch(
        (exp * 1000).toInt(),
        isUtc: true,
      );
      return !_agora().toUtc().isBefore(expiraEm);
    } on FormatException {
      return false;
    }
  }
}
