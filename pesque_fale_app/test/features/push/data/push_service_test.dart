import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/push/data/push_service_firebase.dart';
import 'package:pesque_fale_app/features/push/data/push_service_nulo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'PushServiceNulo não inicia, não pede permissão e não tem token',
    () async {
      const service = PushServiceNulo();

      expect(await service.iniciar(), isFalse);
      expect(await service.pedirPermissao(), isFalse);
      expect(await service.permitido(), isFalse);
      expect(await service.obterToken(), isNull);
      expect(await service.tokenRenovado.isEmpty, isTrue);
      await service.apagarToken();
      expect(await service.toques.isEmpty, isTrue);
      expect(await service.toqueInicial(), isNull);
    },
  );

  test(
    'PushServiceFirebase sem Firebase disponível falha sem lançar',
    () async {
      final service = PushServiceFirebase();

      expect(await service.iniciar(), isFalse);
      expect(await service.iniciar(), isFalse);
      expect(await service.pedirPermissao(), isFalse);
      expect(await service.permitido(), isFalse);
      expect(await service.obterToken(), isNull);
      expect(await service.tokenRenovado.isEmpty, isTrue);
      await service.apagarToken();
      expect(await service.toques.isEmpty, isTrue);
      expect(await service.toqueInicial(), isNull);
    },
  );
}
