import 'usuario.dart';

class AuthResult {
  const AuthResult({
    required this.accessToken,
    required this.usuario,
    this.refreshToken,
  });

  final String accessToken;
  final Usuario usuario;
  final String? refreshToken;

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final refreshToken = json['refresh_token'];
    return AuthResult(
      accessToken: json['access_token']?.toString() ?? '',
      refreshToken: refreshToken is String && refreshToken.isNotEmpty
          ? refreshToken
          : null,
      usuario: Usuario.fromJson(
        (json['usuario'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}
