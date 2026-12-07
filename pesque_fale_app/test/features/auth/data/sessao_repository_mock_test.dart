import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository_mock.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';

import '../support/fake_token_storage.dart';

void main() {
  test('com token salvo restaura o usuário do mock', () async {
    final storage = FakeTokenStorage('mock_access_token');

    final resultado = await SessaoRepositoryMock(
      tokenStorage: storage,
    ).restaurar();

    final restaurada = resultado as SessaoRestaurada;
    expect(restaurada.authResult.accessToken, 'mock_access_token');
    expect(restaurada.authResult.usuario.id, 'mock-id');
    expect(restaurada.authResult.usuario.onboardingConcluido, isTrue);
  });

  test('sem token salvo devolve sessão ausente', () async {
    final resultado = await SessaoRepositoryMock(
      tokenStorage: FakeTokenStorage(),
    ).restaurar();

    expect(resultado, isA<SessaoAusente>());
  });
}
