import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/data/compartilhar_repository.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/enviar_no_chat_sheet.dart';
import 'package:pesque_fale_app/features/chat/providers/inbox_provider.dart';

import '../../support/fakes_compartilhar.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeCompartilharRepository compartilhar;

  setUp(() => compartilhar = FakeCompartilharRepository());

  Future<void> abrir(
    WidgetTester tester,
    InboxProvider inbox, {
    ThemeData? tema,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InboxProvider>.value(value: inbox),
          Provider<CompartilharRepository>.value(value: compartilhar),
        ],
        child: MaterialApp(
          theme: tema ?? AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    EnviarNoChatSheet.show(context, publicacaoId: 'pub-1'),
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

  Future<void> escolherEConfirmar(WidgetTester tester, String nome) async {
    await tester.tap(find.text(nome));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
  }

  testWidgets('lista só as conversas com mensagem', (tester) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(
        conversas: [
          conversaCom('Ana'),
          conversaCom('Bruno'),
          conversaCom('Vazio', ultimaMensagem: null),
        ],
      ),
    );

    await abrir(tester, inbox);

    expect(find.text('Enviar no chat'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('@bruno'), findsOneWidget);
    expect(find.text('Vazio'), findsNothing);
  });

  testWidgets('tocar numa conversa pede confirmação com o nome', (
    tester,
  ) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await abrir(tester, inbox);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();

    expect(find.text('Enviar para Ana?'), findsOneWidget);
    expect(compartilhar.envios, isEmpty);
    final colors = AppTheme.light.extension<AppColors>()!;
    expect(
      tester.widget<Text>(find.text('Enviar')).style?.color,
      isNot(colors.danger),
    );
  });

  testWidgets('cancelar a confirmação não envia e mantém a lista', (
    tester,
  ) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await abrir(tester, inbox);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(compartilhar.envios, isEmpty);
    expect(find.text('Enviar no chat'), findsOneWidget);
  });

  testWidgets('confirmar envia, fecha a sheet e avisa o sucesso', (
    tester,
  ) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await abrir(tester, inbox);

    await escolherEConfirmar(tester, 'Ana');

    expect(compartilhar.envios, [('user-Ana', 'pub-1')]);
    expect(find.text('Enviar no chat'), findsNothing);
    expect(find.text('Enviada para Ana'), findsOneWidget);
  });

  testWidgets('sem mutual follow fecha a sheet e mostra o motivo', (
    tester,
  ) async {
    compartilhar.erro = const SemMutualFollowException();
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await abrir(tester, inbox);

    await escolherEConfirmar(tester, 'Ana');

    expect(find.text('Enviar no chat'), findsNothing);
    expect(
      find.text('Vocês precisam se seguir para conversar.'),
      findsOneWidget,
    );
  });

  testWidgets('erro inesperado mostra a mensagem genérica', (tester) async {
    compartilhar.erro = Exception('boom');
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );
    await abrir(tester, inbox);

    await escolherEConfirmar(tester, 'Ana');

    expect(
      find.text('Não foi possível enviar. Tente novamente.'),
      findsOneWidget,
    );
  });

  testWidgets('enquanto envia, mostra o progresso e trava as outras', (
    tester,
  ) async {
    compartilhar.pendente = Completer<void>();
    final inbox = await inboxCarregada(
      FakeConversasRepository(
        conversas: [conversaCom('Ana'), conversaCom('Bruno')],
      ),
    );
    await abrir(tester, inbox);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final bruno = tester.widget<ListTile>(
      find.ancestor(of: find.text('Bruno'), matching: find.byType(ListTile)),
    );
    expect(bruno.enabled, isFalse);

    compartilhar.pendente!.complete();
    await tester.pumpAndSettle();
    expect(compartilhar.envios, hasLength(1));
    expect(find.text('Enviada para Ana'), findsOneWidget);
  });

  testWidgets('sem conversas explica a regra de se seguirem', (tester) async {
    final inbox = await inboxCarregada(FakeConversasRepository());

    await abrir(tester, inbox);

    expect(find.text('Nenhuma conversa ainda'), findsOneWidget);
    expect(find.textContaining('precisam se seguir'), findsOneWidget);
  });

  testWidgets('abrir com a lista em erro recarrega as conversas', (
    tester,
  ) async {
    final repo = FakeConversasRepository(falhar: true);
    final inbox = await inboxCarregada(repo);
    repo
      ..falhar = false
      ..conversas = [conversaCom('Ana')];

    await abrir(tester, inbox);

    expect(repo.chamadas, 2);
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('erro persistente mostra o aviso e o botão recarrega', (
    tester,
  ) async {
    final repo = FakeConversasRepository(falhar: true);
    final inbox = await inboxCarregada(repo);

    await abrir(tester, inbox);

    expect(
      find.text('Não foi possível carregar suas conversas.'),
      findsOneWidget,
    );

    repo
      ..falhar = false
      ..conversas = [conversaCom('Ana')];
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();

    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('funciona no tema escuro', (tester) async {
    final inbox = await inboxCarregada(
      FakeConversasRepository(conversas: [conversaCom('Ana')]),
    );

    await abrir(tester, inbox, tema: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('Ana'), findsOneWidget);
  });
}
