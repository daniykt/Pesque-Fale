import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.eventos);

  final List<String> eventos;

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async => const AuthResult(
    accessToken: 'acesso',
    usuario: Usuario(
      id: 'eu',
      nome: 'Ana',
      email: 'ana@teste.com',
      onboardingConcluido: true,
    ),
  );

  @override
  Future<void> logout() async => eventos.add('logout');

  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async => throw UnimplementedError();
}

void main() {
  late List<String> eventos;
  late AuthProvider auth;

  setUp(() async {
    eventos = [];
    auth = AuthProvider(repository: _FakeAuthRepository(eventos));
    await auth.login(email: 'ana@teste.com', senha: '123456');
  });

  test('antesDeSair roda com a sessão ainda ativa, antes do logout', () async {
    auth.antesDeSair = () async {
      eventos.add('antesDeSair:${auth.estaLogado}:${auth.token}');
    };

    await auth.signOut();

    expect(eventos, ['antesDeSair:true:acesso', 'logout']);
    expect(auth.estaLogado, isFalse);
  });

  test('erro no antesDeSair não impede o logout', () async {
    auth.antesDeSair = () async => throw StateError('falhou');

    await auth.signOut();

    expect(eventos, ['logout']);
    expect(auth.estaLogado, isFalse);
  });

  test('sem antesDeSair o logout segue igual', () async {
    await auth.signOut();

    expect(eventos, ['logout']);
    expect(auth.estaLogado, isFalse);
  });
}
