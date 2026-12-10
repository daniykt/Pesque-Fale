import 'package:pesque_fale_app/features/auth/data/token_storage.dart';

class FakeTokenStorage extends TokenStorage {
  FakeTokenStorage([this.token, this.refreshToken]);

  String? token;
  String? refreshToken;
  int limpezas = 0;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> saveToken(String token) async => this.token = token;

  @override
  Future<void> clearToken() async {
    limpezas++;
    token = null;
  }

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> saveRefreshToken(String token) async => refreshToken = token;

  @override
  Future<void> clearRefreshToken() async => refreshToken = null;
}
