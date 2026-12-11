import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository_mock.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository_mock.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';

import '../support/fake_token_storage.dart';

void main() {
  late FakeTokenStorage storage;
  late AuthRepositoryMock auth;

  setUp(() {
    storage = FakeTokenStorage();
    auth = AuthRepositoryMock(tokenStorage: storage);
  });

  Future<SessaoRestaurada> reabrir() async {
    final resultado = await SessaoRepositoryMock(
      tokenStorage: storage,
    ).restaurar();
    return resultado as SessaoRestaurada;
  }

  test(
    'admin@teste.com entra como admin e continua admin ao reabrir',
    () async {
      final resultado = await auth.login(email: 'admin@teste.com', senha: 'x');

      expect(resultado.usuario.isAdmin, isTrue);
      expect((await reabrir()).authResult.usuario.isAdmin, isTrue);
    },
  );

  test('outro email entra como usuário comum, também ao reabrir', () async {
    final resultado = await auth.login(email: 'pescador@teste.com', senha: 'x');

    expect(resultado.usuario.role, 'usuario');
    expect(resultado.usuario.isAdmin, isFalse);
    expect((await reabrir()).authResult.usuario.isAdmin, isFalse);
  });

  test('cadastro com admin@teste.com não vira admin', () async {
    final resultado = await auth.cadastrar(
      nome: 'Pescador',
      email: 'admin@teste.com',
      senha: '123456',
      confirmarSenha: '123456',
    );

    expect(resultado.usuario.isAdmin, isFalse);
    expect((await reabrir()).authResult.usuario.isAdmin, isFalse);
  });
}
