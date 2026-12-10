import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/data/compartilhar_repository.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/data/mutuos_repository.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/enviar_no_chat_sheet.dart';
import 'package:pesque_fale_app/features/chat/providers/inbox_provider.dart';

import '../../support/fakes_compartilhar.dart';
import '../../support/fakes_mutuos.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeCompartilharRepository compartilhar;
  late FakeMutuosRepository mutuos;

  setUp(() {
    compartilhar = FakeCompartilharRepository();
    mutuos = FakeMutuosRepository();
  });

  Future<void> abrir(
    WidgetTester tester,
    InboxProvider inbox, {
    ThemeData? tema,
    bool esperarAnimacoes = true,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InboxProvider>.value(value: inbox),
          Provider<CompartilharRepository>.value(value: compartilhar),
          Provider<MutuosRepository>.value(value: mutuos),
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
    if (esperarAnimacoes) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  double topo(WidgetTester tester, String texto) =>
      tester.getTopLeft(find.text(texto)).dy;

  ListTile itemDe(WidgetTester tester, String nome) => tester.widget<ListTile>(
    find.ancestor(of: find.text(nome), matching: find.byType(ListTile)),
  );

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

  group('seguidores mútuos', () {
    testWidgets('mostra as duas seções, com Conversas primeiro', (
      tester,
    ) async {
      mutuos.contatos = [mutuoCom('Carla'), mutuoCom('Davi')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );

      await abrir(tester, inbox);

      expect(topo(tester, 'Conversas'), lessThan(topo(tester, 'Ana')));
      expect(topo(tester, 'Ana'), lessThan(topo(tester, 'Seguidores mútuos')));
      expect(
        topo(tester, 'Seguidores mútuos'),
        lessThan(topo(tester, 'Carla')),
      );
      expect(topo(tester, 'Carla'), lessThan(topo(tester, 'Davi')));
      expect(find.text('@carla'), findsOneWidget);
    });

    testWidgets('só com conversas, não mostra cabeçalhos', (tester) async {
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );

      await abrir(tester, inbox);

      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Conversas'), findsNothing);
      expect(find.text('Seguidores mútuos'), findsNothing);
    });

    testWidgets('só com mútuos, lista os mútuos sem cabeçalhos', (
      tester,
    ) async {
      mutuos.contatos = [mutuoCom('Carla')];
      final inbox = await inboxCarregada(FakeConversasRepository());

      await abrir(tester, inbox);

      expect(find.text('Carla'), findsOneWidget);
      expect(find.text('Nenhuma conversa ainda'), findsNothing);
      expect(find.text('Conversas'), findsNothing);
      expect(find.text('Seguidores mútuos'), findsNothing);
    });

    testWidgets('não repete quem já tem conversa', (tester) async {
      mutuos.contatos = [mutuoCom('Ana'), mutuoCom('Carla')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );

      await abrir(tester, inbox);

      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Carla'), findsOneWidget);
    });

    testWidgets('enquanto os mútuos carregam, as conversas já aparecem', (
      tester,
    ) async {
      mutuos.pendente = Completer<void>();
      mutuos.contatos = [mutuoCom('Carla')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );

      await abrir(tester, inbox, esperarAnimacoes: false);

      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Seguidores mútuos'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      mutuos.pendente!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Carla'), findsOneWidget);
    });

    testWidgets(
      'erro só nos mútuos mantém as conversas e permite tentar de novo',
      (tester) async {
        mutuos.erro = const NetworkException();
        mutuos.contatos = [mutuoCom('Carla')];
        final inbox = await inboxCarregada(
          FakeConversasRepository(conversas: [conversaCom('Ana')]),
        );

        await abrir(tester, inbox);

        expect(find.text('Ana'), findsOneWidget);
        expect(
          find.text('Não foi possível carregar seus seguidores mútuos.'),
          findsOneWidget,
        );

        mutuos.erro = null;
        await tester.tap(find.text('Tentar de novo'));
        await tester.pumpAndSettle();

        expect(find.text('Carla'), findsOneWidget);
        expect(find.text('Ana'), findsOneWidget);
      },
    );

    testWidgets('rolar até o fim carrega mais mútuos', (tester) async {
      mutuos.contatos = mutuosNumerados(25);
      final inbox = await inboxCarregada(FakeConversasRepository());

      await abrir(tester, inbox);
      expect(mutuos.chamadas, [(1, 20)]);

      await tester.scrollUntilVisible(
        find.text('Pessoa 25'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      expect(mutuos.chamadas, [(1, 20), (2, 20)]);
      expect(find.text('Pessoa 25'), findsOneWidget);
    });

    testWidgets('erro ao carregar mais mostra Tentar de novo no fim', (
      tester,
    ) async {
      mutuos.contatos = mutuosNumerados(25);
      final inbox = await inboxCarregada(FakeConversasRepository());
      await abrir(tester, inbox);
      mutuos.erro = const NetworkException();

      await tester.scrollUntilVisible(
        find.text('Tentar de novo'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Pessoa 20'), findsOneWidget);

      mutuos.erro = null;
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Pessoa 25'),
        300,
        scrollable: find.byType(Scrollable).last,
      );

      expect(find.text('Pessoa 25'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsNothing);
    });

    testWidgets('enviar para um mútuo confirma, envia e avisa', (tester) async {
      mutuos.contatos = [mutuoCom('Carla')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );
      await abrir(tester, inbox);

      await tester.tap(find.text('Carla'));
      await tester.pumpAndSettle();
      expect(find.text('Enviar para Carla?'), findsOneWidget);
      await tester.tap(find.text('Enviar'));
      await tester.pumpAndSettle();

      expect(compartilhar.envios, [('user-Carla', 'pub-1')]);
      expect(find.text('Enviada para Carla'), findsOneWidget);
    });

    testWidgets('enquanto envia para um mútuo, trava as duas seções', (
      tester,
    ) async {
      compartilhar.pendente = Completer<void>();
      mutuos.contatos = [mutuoCom('Carla'), mutuoCom('Davi')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );
      await abrir(tester, inbox);

      await tester.tap(find.text('Carla'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Carla'),
            matching: find.byType(ListTile),
          ),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(itemDe(tester, 'Carla').enabled, isFalse);
      expect(itemDe(tester, 'Ana').enabled, isFalse);
      expect(itemDe(tester, 'Davi').enabled, isFalse);

      compartilhar.pendente!.complete();
      await tester.pumpAndSettle();
      expect(compartilhar.envios, hasLength(1));
    });

    testWidgets('as duas seções funcionam no tema escuro', (tester) async {
      mutuos.contatos = [mutuoCom('Carla')];
      final inbox = await inboxCarregada(
        FakeConversasRepository(conversas: [conversaCom('Ana')]),
      );

      await abrir(tester, inbox, tema: AppTheme.dark);

      expect(tester.takeException(), isNull);
      expect(find.text('Seguidores mútuos'), findsOneWidget);
      expect(find.text('Carla'), findsOneWidget);
    });
  });
}
