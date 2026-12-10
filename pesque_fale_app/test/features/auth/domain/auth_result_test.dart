import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';

void main() {
  const usuario = {
    'id': 'u1',
    'nome': 'Fulano',
    'email': 'fulano@teste.com',
    'onboardingConcluido': true,
  };

  test('lê o refresh_token quando a API manda', () {
    final result = AuthResult.fromJson({
      'access_token': 'acesso',
      'refresh_token': 'renovacao',
      'usuario': usuario,
    });

    expect(result.accessToken, 'acesso');
    expect(result.refreshToken, 'renovacao');
    expect(result.usuario.id, 'u1');
  });

  test('refreshToken é nulo quando a API não manda o campo', () {
    final result = AuthResult.fromJson({
      'access_token': 'acesso',
      'usuario': usuario,
    });

    expect(result.accessToken, 'acesso');
    expect(result.refreshToken, isNull);
  });

  test('refreshToken é nulo quando vem vazio ou com outro tipo', () {
    for (final valor in <Object?>['', 123, null]) {
      final result = AuthResult.fromJson({
        'access_token': 'acesso',
        'refresh_token': valor,
        'usuario': usuario,
      });
      expect(result.refreshToken, isNull, reason: 'valor: $valor');
    }
  });
}
