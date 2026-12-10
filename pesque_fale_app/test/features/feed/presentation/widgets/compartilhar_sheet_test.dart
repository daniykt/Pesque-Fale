import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/chat/data/compartilhar_repository.dart';
import 'package:pesque_fale_app/features/chat/data/mutuos_repository.dart';
import 'package:pesque_fale_app/features/chat/providers/inbox_provider.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/presentation/widgets/compartilhar_sheet.dart';

import '../../../chat/support/fakes_compartilhar.dart';
import '../../../chat/support/fakes_mutuos.dart';
import '../../../perfil/support/fakes_perfil_detalhe.dart';

Publicacao _publicacao({String? descricao = 'Tucunaré na represa'}) =>
    Publicacao(
      id: 'pub-1',
      autorId: 'bruno',
      autorNome: 'Bruno Pescador',
      descricao: descricao,
      comentariosCount: 0,
      criadoEm: DateTime(2026, 1, 1),
      atualizadoEm: DateTime(2026, 1, 1),
    );

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const canalShare = MethodChannel('dev.fluttercommunity.plus/share');
  final compartilhados = <String>[];

  setUp(() {
    compartilhados.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canalShare, (chamada) async {
          compartilhados.add((chamada.arguments as Map)['text'] as String);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canalShare, null);
  });

  Future<void> abrir(
    WidgetTester tester, {
    required AuthProvider auth,
    ThemeData? tema,
  }) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<InboxProvider>.value(value: inbox),
          Provider<CompartilharRepository>.value(
            value: FakeCompartilharRepository(),
          ),
          Provider<MutuosRepository>.value(value: FakeMutuosRepository()),
        ],
        child: MaterialApp(
          theme: tema ?? AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => CompartilharSheet.show(context, _publicacao()),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('mostra as duas opções', (tester) async {
    await abrir(tester, auth: await authLogado());

    expect(find.text('Enviar no chat'), findsOneWidget);
    expect(find.text('Compartilhar fora do app'), findsOneWidget);
  });

  testWidgets('fora do app manda o texto da publicação', (tester) async {
    await abrir(tester, auth: await authLogado());

    await tester.tap(find.text('Compartilhar fora do app'));
    await tester.pumpAndSettle();

    expect(compartilhados, [
      'Confira a publicação de Bruno Pescador no Pesque & Fale: '
          'Tucunaré na represa',
    ]);
    expect(find.text('Enviar no chat'), findsNothing);
  });

  testWidgets('enviar no chat abre a lista de conversas', (tester) async {
    await abrir(tester, auth: await authLogado());

    await tester.tap(find.text('Enviar no chat'));
    await tester.pumpAndSettle();

    expect(find.text('Compartilhar fora do app'), findsNothing);
    expect(find.text('Enviar no chat'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(compartilhados, isEmpty);
  });

  testWidgets('enviar no chat sem login pede para entrar', (tester) async {
    await abrir(tester, auth: AuthProvider(repository: FakeAuthRepository()));

    await tester.tap(find.text('Enviar no chat'));
    await tester.pumpAndSettle();

    expect(find.text('Faça login para interagir'), findsOneWidget);
    expect(find.text('Ana'), findsNothing);
  });

  testWidgets('funciona no tema escuro', (tester) async {
    await abrir(tester, auth: await authLogado(), tema: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('Enviar no chat'), findsOneWidget);
  });

  test('texto sem descrição não deixa os dois-pontos', () {
    expect(
      CompartilharSheet.textoCompartilhamento(_publicacao(descricao: '')),
      'Confira a publicação de Bruno Pescador no Pesque & Fale',
    );
  });
}
