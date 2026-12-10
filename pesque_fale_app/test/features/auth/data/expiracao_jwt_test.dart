import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/expiracao_jwt.dart';

import '../support/jwt_teste.dart';

void main() {
  test('lê o exp do payload em UTC', () {
    final expiraEm = DateTime.utc(2026, 12, 10, 15, 30);

    expect(expiracaoDoJwt(jwtQueExpiraEm(expiraEm)), expiraEm);
  });

  test('token que não é JWT não tem expiração', () {
    expect(expiracaoDoJwt('mock_access_token'), isNull);
    expect(expiracaoDoJwt('a.b'), isNull);
  });

  test('payload ilegível ou sem exp não tem expiração', () {
    expect(expiracaoDoJwt('cabecalho.%%%.assinatura'), isNull);
    expect(expiracaoDoJwt('cabecalho.eyJpZCI6InUxIn0.assinatura'), isNull);
  });
}
