import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push_service.dart';

class PushServiceFirebase implements PushService {
  Future<bool>? _inicio;
  FirebaseMessaging? _messaging;

  @override
  Future<bool> iniciar() => _inicio ??= _iniciar();

  Future<bool> _iniciar() async {
    try {
      await Firebase.initializeApp();
      _messaging = FirebaseMessaging.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> pedirPermissao() async {
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      return _autorizado(await messaging.requestPermission());
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> permitido() async {
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      return _autorizado(await messaging.getNotificationSettings());
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> obterToken() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      // ignore: deprecated_member_use
      return await messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<String> get tokenRenovado =>
      // ignore: deprecated_member_use
      _messaging?.onTokenRefresh ?? const Stream.empty();

  @override
  Future<void> apagarToken() async {
    final messaging = _messaging;
    if (messaging == null) return;
    try {
      // ignore: deprecated_member_use
      await messaging.deleteToken();
    } catch (_) {}
  }

  @override
  Stream<Map<String, String>> get toques => _messaging == null
      ? const Stream.empty()
      : FirebaseMessaging.onMessageOpenedApp.map((m) => _dados(m.data));

  @override
  Future<Map<String, String>?> toqueInicial() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      final mensagem = await messaging.getInitialMessage();
      return mensagem == null ? null : _dados(mensagem.data);
    } catch (_) {
      return null;
    }
  }

  Map<String, String> _dados(Map<String, dynamic> data) => {
    for (final e in data.entries)
      if (e.value != null) e.key: e.value.toString(),
  };

  bool _autorizado(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;
}
