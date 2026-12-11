import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';

void main() {
  Map<String, dynamic> json([Map<String, dynamic> extra = const {}]) => {
    'id': '1',
    'nome': 'Pescador',
    'email': 'pescador@teste.com',
    'onboardingConcluido': true,
    ...extra,
  };

  group('Usuario.role', () {
    test('sem o campo role (API sem a migration 012) vira usuario', () {
      final usuario = Usuario.fromJson(json());

      expect(usuario.role, 'usuario');
      expect(usuario.isAdmin, isFalse);
    });

    test('role null vira usuario', () {
      final usuario = Usuario.fromJson(json({'role': null}));

      expect(usuario.role, 'usuario');
      expect(usuario.isAdmin, isFalse);
    });

    test('role admin liga o isAdmin', () {
      final usuario = Usuario.fromJson(json({'role': 'admin'}));

      expect(usuario.role, 'admin');
      expect(usuario.isAdmin, isTrue);
    });

    test('role desconhecido não é admin', () {
      expect(Usuario.fromJson(json({'role': 'moderador'})).isAdmin, isFalse);
    });

    test('o construtor usa usuario por padrão', () {
      const usuario = Usuario(
        id: '1',
        nome: 'Pescador',
        email: 'pescador@teste.com',
        onboardingConcluido: true,
      );

      expect(usuario.role, 'usuario');
      expect(usuario.isAdmin, isFalse);
    });

    test('copyWith mantém o role quando não é informado', () {
      final admin = Usuario.fromJson(json({'role': 'admin'}));

      final editado = admin.copyWith(nome: 'Outro nome');

      expect(editado.isAdmin, isTrue);
      expect(editado.nome, 'Outro nome');
    });

    test('copyWith troca o role quando é informado', () {
      final admin = Usuario.fromJson(json({'role': 'admin'}));

      expect(admin.copyWith(role: 'usuario').isAdmin, isFalse);
    });
  });
}
