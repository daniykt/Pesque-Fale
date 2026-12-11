import 'push_service.dart';

class PushServiceNulo implements PushService {
  const PushServiceNulo();

  @override
  Future<bool> iniciar() async => false;

  @override
  Future<bool> pedirPermissao() async => false;

  @override
  Future<bool> permitido() async => false;

  @override
  Future<String?> obterToken() async => null;

  @override
  Stream<String> get tokenRenovado => const Stream.empty();

  @override
  Future<void> apagarToken() async {}

  @override
  Stream<Map<String, String>> get toques => const Stream.empty();

  @override
  Future<Map<String, String>?> toqueInicial() async => null;
}
