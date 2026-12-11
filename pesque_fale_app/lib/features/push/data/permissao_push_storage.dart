import 'package:shared_preferences/shared_preferences.dart';

class PermissaoPushStorage {
  static const _chave = 'push_permissao_pedida';

  Future<bool> jaPediu() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_chave) ?? false;
  }

  Future<void> marcarComoPedida() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_chave, true);
  }
}
