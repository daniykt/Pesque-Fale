import 'package:pesque_fale_app/features/auth/data/token_storage.dart';

class FakeTokenStorage extends TokenStorage {
  FakeTokenStorage([this.token]);

  String? token;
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
}
