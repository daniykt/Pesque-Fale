import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final valores = <String, String?>{};

  setUp(() {
    valores.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map;
          switch (call.method) {
            case 'write':
              valores[args['key'] as String] = args['value'] as String?;
              return null;
            case 'read':
              return valores[args['key'] as String];
            case 'delete':
              valores.remove(args['key'] as String);
              return null;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'saveTokens guarda os dois, com a chave do access token de antes',
    () async {
      final storage = TokenStorage();

      await storage.saveTokens(
        accessToken: 'acesso',
        refreshToken: 'renovacao',
      );

      expect(valores, {'access_token': 'acesso', 'refresh_token': 'renovacao'});
      expect(await storage.readToken(), 'acesso');
      expect(await storage.readRefreshToken(), 'renovacao');
    },
  );

  test(
    'saveTokens sem refresh apaga o refresh guardado de outra sessão',
    () async {
      final storage = TokenStorage();
      await storage.saveTokens(
        accessToken: 'conta-a',
        refreshToken: 'refresh-a',
      );

      await storage.saveTokens(accessToken: 'conta-b');

      expect(valores, {'access_token': 'conta-b'});
      expect(await storage.readRefreshToken(), isNull);
    },
  );

  test('clearTokens apaga os dois', () async {
    final storage = TokenStorage();
    await storage.saveTokens(accessToken: 'acesso', refreshToken: 'renovacao');

    await storage.clearTokens();

    expect(valores, isEmpty);
  });

  test('clearToken continua apagando só o access token', () async {
    final storage = TokenStorage();
    await storage.saveTokens(accessToken: 'acesso', refreshToken: 'renovacao');

    await storage.clearToken();

    expect(valores, {'refresh_token': 'renovacao'});
  });
}
