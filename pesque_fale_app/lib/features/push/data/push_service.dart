abstract class PushService {
  Future<bool> iniciar();

  Future<bool> pedirPermissao();

  Future<bool> permitido();

  Future<String?> obterToken();

  Stream<String> get tokenRenovado;

  Future<void> apagarToken();
}
