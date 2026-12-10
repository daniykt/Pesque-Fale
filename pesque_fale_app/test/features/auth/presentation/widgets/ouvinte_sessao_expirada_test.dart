import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/presentation/widgets/ouvinte_sessao_expirada.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:provider/provider.dart';

import '../../support/api_refresh_falsa.dart';
import '../../support/fake_token_storage.dart';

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
  }) async => const AuthResult(
    accessToken: 'acesso-velho',
    usuario: Usuario(
      id: '1',
      nome: 'Pescador',
      email: 'pescador@teste.com',
      onboardingConcluido: true,
    ),
  );

  @override
  Future<void> logout() async {}
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late ApiRefreshFalsa api;
  late RenovadorSessao renovador;
  late AuthProvider auth;

  setUp(() async {
    api = ApiRefreshFalsa();
    renovador = RenovadorSessao(
      apiClient: api.apiClient,
      tokenStorage: FakeTokenStorage('acesso-velho', 'refresh-velho'),
    );
    auth = AuthProvider(
      repository: _FakeAuthRepository(),
      renovador: renovador,
    );
    await auth.login(email: 'pescador@teste.com', senha: '123456');
  });

  Future<void> abrirApp(WidgetTester tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          navigatorKey: navigatorKey,
          builder: (context, child) =>
              OuvinteSessaoExpirada(navigatorKey: navigatorKey, child: child!),
          initialRoute: '/home',
          routes: {
            '/home': (_) => const Scaffold(body: Text('Início')),
            '/detalhe': (_) => const Scaffold(body: Text('Detalhe')),
            '/login': (_) => const Scaffold(body: Text('Tela de login')),
          },
        ),
      ),
    );
    navigatorKey.currentState!.pushNamed('/detalhe');
    await tester.pumpAndSettle();
  }

  testWidgets(
    'várias requisições com o refresh recusado voltam ao login uma vez, com um aviso só',
    (tester) async {
      await abrirApp(tester);
      api.segurar = true;
      api.responder = (_) => ApiRefreshFalsa.recusado();
      final cliente = ClienteAutenticado(renovador: renovador);

      final chamadas = [
        for (var i = 0; i < 3; i++)
          cliente.enviar((_) async => http.Response('negado', 401)),
      ];
      await tester.pump();
      api.liberar();
      await tester.pump();
      final respostas = await Future.wait(chamadas);
      await tester.pumpAndSettle();

      expect(find.text('Tela de login'), findsOneWidget);
      expect(find.text('Detalhe'), findsNothing);
      expect(find.text('Início'), findsNothing);
      expect(find.text(OuvinteSessaoExpirada.mensagem), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(respostas.map((r) => r.statusCode), [401, 401, 401]);
      expect(api.refreshEnviados, hasLength(1));
      expect(auth.estaLogado, isFalse);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);

      auth.encerrarSessao();
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
    },
  );

  testWidgets('signOut comum não mostra o aviso nem navega', (tester) async {
    await abrirApp(tester);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(find.text('Detalhe'), findsOneWidget);
    expect(find.text(OuvinteSessaoExpirada.mensagem), findsNothing);
  });
}
