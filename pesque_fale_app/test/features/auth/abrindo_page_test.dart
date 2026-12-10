import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/servidor/servidor_status_provider.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository.dart';
import 'package:pesque_fale_app/features/auth/data/sessao_repository_http.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/resultado_sessao.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/presentation/abrindo/abrindo_page.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';

import 'support/fake_token_storage.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async => throw UnimplementedError();

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async => throw UnimplementedError();

  @override
  Future<void> logout() async {}
}

class _FakeSessaoRepository implements SessaoRepository {
  _FakeSessaoRepository(this.resultados);

  final List<ResultadoSessao> resultados;
  int chamadas = 0;

  @override
  Future<ResultadoSessao> restaurar() async => resultados[chamadas++];
}

SessaoRestaurada _restaurada({required bool onboardingConcluido}) =>
    SessaoRestaurada(
      AuthResult(
        accessToken: 'token-salvo',
        usuario: Usuario(
          id: 'user-1',
          nome: 'Ana',
          email: 'ana@teste.com',
          onboardingConcluido: onboardingConcluido,
        ),
      ),
    );

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late AuthProvider auth;

  Future<void> montar(
    WidgetTester tester,
    SessaoRepository sessao, {
    ThemeData? tema,
  }) async {
    auth = AuthProvider(
      repository: _FakeAuthRepository(),
      sessaoRepository: sessao,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ServidorStatusProvider.pronto(),
          ),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: MaterialApp(
          theme: tema ?? AppTheme.light,
          initialRoute: '/abrindo',
          routes: {
            '/abrindo': (_) => const AbrindoPage(),
            '/entrando': (_) => const Scaffold(body: Text('ENTRANDO')),
            '/onboarding': (_) => const Scaffold(body: Text('TUTORIAL')),
            '/login': (_) => const Scaffold(body: Text('LOGIN')),
            '/cadastro': (_) => const Scaffold(body: Text('CADASTRO')),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sessão restaurada com onboarding concluído vai para /entrando', (
    tester,
  ) async {
    await montar(
      tester,
      _FakeSessaoRepository([_restaurada(onboardingConcluido: true)]),
    );

    expect(find.text('ENTRANDO'), findsOneWidget);
    expect(auth.estaLogado, isTrue);
    expect(auth.token, 'token-salvo');
  });

  testWidgets('sessão restaurada sem onboarding vai para /onboarding', (
    tester,
  ) async {
    await montar(
      tester,
      _FakeSessaoRepository([_restaurada(onboardingConcluido: false)]),
    );

    expect(find.text('TUTORIAL'), findsOneWidget);
  });

  testWidgets('sessão expirada vai para /login e avisa', (tester) async {
    await montar(tester, _FakeSessaoRepository([const SessaoExpirada()]));

    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text('Sua sessão expirou. Entre de novo.'), findsOneWidget);
    expect(auth.estaLogado, isFalse);
  });

  testWidgets('sem sessão salva vai para /cadastro', (tester) async {
    await montar(tester, _FakeSessaoRepository([const SessaoAusente()]));

    expect(find.text('CADASTRO'), findsOneWidget);
  });

  testWidgets('sem conexão mostra as opções e tenta de novo', (tester) async {
    final sessao = _FakeSessaoRepository([
      const SessaoSemConexao(),
      _restaurada(onboardingConcluido: true),
    ]);
    await montar(tester, sessao);

    expect(find.text('Não foi possível conectar ao servidor.'), findsOneWidget);
    expect(find.text('Entrar com outra conta'), findsOneWidget);

    await tester.tap(find.text('TENTAR DE NOVO'));
    await tester.pumpAndSettle();

    expect(sessao.chamadas, 2);
    expect(find.text('ENTRANDO'), findsOneWidget);
  });

  testWidgets('entrar com outra conta vai para /login sem apagar o token', (
    tester,
  ) async {
    final storage = FakeTokenStorage('token-salvo');
    final apiClient = AuthApiClient(
      baseUrl: 'http://test.local/v1',
      client: MockClient((_) async => throw http.ClientException('off')),
    );
    await montar(
      tester,
      SessaoRepositoryHttp(
        apiClient: apiClient,
        tokenStorage: storage,
        renovador: RenovadorSessao(apiClient: apiClient, tokenStorage: storage),
      ),
    );

    await tester.tap(find.text('Entrar com outra conta'));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN'), findsOneWidget);
    expect(storage.token, 'token-salvo');
    expect(storage.limpezas, 0);
  });

  testWidgets('tela sem conexão funciona no tema escuro', (tester) async {
    await montar(
      tester,
      _FakeSessaoRepository([const SessaoSemConexao()]),
      tema: AppTheme.dark,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Não foi possível conectar ao servidor.'), findsOneWidget);
  });
}
