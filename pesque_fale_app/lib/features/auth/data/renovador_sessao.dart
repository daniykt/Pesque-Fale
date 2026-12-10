import 'auth_api_client.dart';
import 'auth_exceptions.dart';
import 'expiracao_jwt.dart';
import 'token_storage.dart';

class RenovadorSessao {
  RenovadorSessao({
    required this.apiClient,
    required this.tokenStorage,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  static const margem = Duration(minutes: 1);
  static const intervaloMinimo = Duration(minutes: 5);

  final AuthApiClient apiClient;
  final TokenStorage tokenStorage;
  final DateTime Function() _agora;

  void Function(String token)? aoRenovar;
  void Function()? aoEncerrar;

  Future<String>? _emAndamento;
  DateTime? _ultimaRenovacao;
  String? _tokenRenovado;

  Future<String?> tokenValido() async {
    final token = await tokenStorage.readToken();
    if (token == null || token.isEmpty) return null;

    if (!_deveRenovarAntes(token)) return token;

    try {
      return await renovar(tokenRejeitado: token);
    } catch (_) {
      return token;
    }
  }

  bool _deveRenovarAntes(String token) {
    final expiraEm = expiracaoDoJwt(token);
    final agora = _agora().toUtc();
    if (expiraEm == null || expiraEm.isAfter(agora.add(margem))) return false;
    if (token == _tokenRenovado) return false;
    final ultima = _ultimaRenovacao;
    return ultima == null || agora.difference(ultima) >= intervaloMinimo;
  }

  Future<String> renovar({String? tokenRejeitado}) {
    return _emAndamento ??= _renovar(
      tokenRejeitado,
    ).whenComplete(() => _emAndamento = null);
  }

  Future<String> _renovar(String? tokenRejeitado) async {
    final atual = await tokenStorage.readToken();
    if (atual == null || atual.isEmpty) throw const SessaoInvalidaException();
    if (tokenRejeitado != null && atual != tokenRejeitado) return atual;

    final refreshToken = await tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _encerrar();
      throw const SessaoInvalidaException();
    }

    try {
      final tokens = await apiClient.renovar(refreshToken);
      if (await tokenStorage.readRefreshToken() != refreshToken) {
        throw const SessaoInvalidaException();
      }
      await tokenStorage.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
      _ultimaRenovacao = _agora().toUtc();
      _tokenRenovado = tokens.accessToken;
      aoRenovar?.call(tokens.accessToken);
      return tokens.accessToken;
    } on SessaoInvalidaException {
      if (await tokenStorage.readRefreshToken() == refreshToken) {
        await _encerrar();
      }
      rethrow;
    }
  }

  Future<void> _encerrar() async {
    await tokenStorage.clearTokens();
    aoEncerrar?.call();
  }
}
