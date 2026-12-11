import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/core/router/rota_videos.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/providers/publicacoes_store.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository.dart';
import 'package:pesque_fale_app/features/videos/domain/reprodutor_video.dart';
import 'package:provider/provider.dart';

import '../support/reprodutor_falso.dart';
import '../support/videos_repository_falso.dart';

Future<void> assentar(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late FabricaReprodutores fabrica;
  late VideosRepositoryFalso repo;
  late GlobalKey<NavigatorState> navegador;

  setUp(() {
    fabrica = FabricaReprodutores();
    repo = VideosRepositoryFalso(
      List.generate(4, (i) => videoDeTeste(i, descricao: 'Pescaria $i no rio')),
    );
    navegador = GlobalKey<NavigatorState>();
  });

  ReprodutorFalso r(int i) => fabrica.doVideo(videoDeTeste(i).videoUrl!);

  Future<void> abrir(
    WidgetTester tester, {
    Publicacao? inicial,
    ThemeData? tema,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<VideosRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => PublicacoesStore()),
        ],
        child: MaterialApp(
          navigatorKey: navegador,
          theme: tema ?? AppTheme.light,
          home: const Scaffold(body: Text('feed')),
          onGenerateRoute: (settings) =>
              rotaVideos(settings, criarReprodutor: fabrica.criar) ??
              MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('outra tela')),
              ),
        ),
      ),
    );
    navegador.currentState!.pushNamed(rotaVideosNome, arguments: inicial);
    await assentar(tester);
  }

  testWidgets('abre no primeiro vídeo, que toca sem som quando fica pronto', (
    tester,
  ) async {
    await abrir(tester);

    expect(find.text('Vídeos'), findsOneWidget);
    expect(find.text('Pescador 0'), findsOneWidget);
    expect(find.text('Pescaria 0 no rio'), findsOneWidget);
    expect(fabrica.criados.map((c) => c.url), [
      videoDeTeste(0).videoUrl,
      videoDeTeste(1).videoUrl,
    ]);

    r(0).ficarPronto();
    await tester.pump();

    expect(r(0).atual, SituacaoReprodutor.tocando);
    expect(r(0).volume, 0);
    expect(
      find.byKey(ValueKey('imagem-${videoDeTeste(0).videoUrl}')),
      findsOneWidget,
    );
    expect(find.byTooltip('Ligar o som'), findsOneWidget);
  });

  testWidgets('o vídeo aberto pelo feed vem primeiro', (tester) async {
    await abrir(
      tester,
      inicial: videoDeTeste(2, descricao: 'Pescaria 2 no rio'),
    );

    expect(find.text('Pescador 2'), findsOneWidget);
    expect(fabrica.criados.first.url, videoDeTeste(2).videoUrl);
  });

  testWidgets('um toque no vídeo liga e desliga o som', (tester) async {
    await abrir(tester);
    r(0).ficarPronto();
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('video-toque')));
    await tester.pump();
    expect(r(0).volume, 1);
    expect(find.byTooltip('Desligar o som'), findsOneWidget);

    await tester.tap(find.byTooltip('Desligar o som'));
    await tester.pump();
    expect(r(0).volume, 0);
  });

  testWidgets('rolar para cima toca o próximo e descarta o que ficou longe', (
    tester,
  ) async {
    await abrir(tester);
    r(0).ficarPronto();
    r(1).ficarPronto();
    await tester.pump();

    await tester.fling(
      find.byKey(const ValueKey('video-toque')).first,
      const Offset(0, -600),
      2000,
    );
    await assentar(tester);

    expect(find.text('Pescador 1'), findsOneWidget);
    expect(r(1).atual, SituacaoReprodutor.tocando);
    expect(r(0).vezes('pausar'), greaterThanOrEqualTo(1));
    expect(r(2).chamadas, contains('iniciar'));

    await tester.fling(
      find.byKey(const ValueKey('video-toque')).first,
      const Offset(0, -600),
      2000,
    );
    await assentar(tester);

    expect(r(0).descartado, isTrue);
    expect(r(1).descartado, isTrue);
    expect(r(2).descartado, isFalse);
    expect(r(3).chamadas, contains('iniciar'));
  });

  testWidgets('depois de 2 voltas mostra "Assistir de novo"', (tester) async {
    await abrir(tester);
    r(0).ficarPronto();
    r(0).terminar();
    await tester.pump();
    expect(find.text('Assistir de novo'), findsNothing);

    r(0).terminar();
    await tester.pump();
    expect(find.text('Assistir de novo'), findsOneWidget);

    await tester.tap(find.text('Assistir de novo'));
    await tester.pump();
    expect(find.text('Assistir de novo'), findsNothing);
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  testWidgets('pausa quando outra tela abre por cima e volta ao fechar', (
    tester,
  ) async {
    await abrir(tester);
    r(0).ficarPronto();
    await tester.pump();

    navegador.currentState!.pushNamed('/outra');
    await assentar(tester);
    expect(r(0).atual, SituacaoReprodutor.pronto);

    navegador.currentState!.pop();
    await assentar(tester);
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  testWidgets('pausa quando o app vai para segundo plano', (tester) async {
    await abrir(tester);
    r(0).ficarPronto();
    await tester.pump();

    for (final estado in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pump();
    expect(r(0).atual, SituacaoReprodutor.pronto);

    for (final estado in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pump();
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  testWidgets('sair da página descarta todos os reprodutores', (tester) async {
    await abrir(tester);

    navegador.currentState!.pop();
    await assentar(tester);

    expect(find.text('feed'), findsOneWidget);
    expect(fabrica.criados, isNotEmpty);
    expect(fabrica.criados.every((c) => c.descartado), isTrue);
  });

  testWidgets('vídeo que falha mostra a mensagem e tenta de novo', (
    tester,
  ) async {
    await abrir(tester);
    final antigo = r(0)..falhar();
    await tester.pump();

    expect(find.text('Não foi possível carregar o vídeo.'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    await assentar(tester);

    expect(antigo.descartado, isTrue);
    expect(r(0), isNot(same(antigo)));
    expect(find.text('Não foi possível carregar o vídeo.'), findsNothing);
  });

  testWidgets('lista vazia e erro mostram mensagens claras', (tester) async {
    repo.todos.clear();
    await abrir(tester);
    expect(
      find.text('Ainda não há vídeos. Publique o primeiro!'),
      findsOneWidget,
    );

    navegador.currentState!.pop();
    await assentar(tester);
    repo.erro = const VideosIndisponiveisException(
      'Os vídeos ainda não estão disponíveis.',
    );
    navegador.currentState!.pushNamed(rotaVideosNome);
    await assentar(tester);

    expect(find.text('Os vídeos ainda não estão disponíveis.'), findsOneWidget);
    repo
      ..erro = null
      ..todos.add(videoDeTeste(0));
    await tester.tap(find.text('Tentar de novo'));
    await assentar(tester);
    expect(find.text('Pescador 0'), findsOneWidget);
  });

  testWidgets('tema escuro, rótulos e alvos de toque de 48 dp', (tester) async {
    final semantica = tester.ensureSemantics();
    await abrir(tester, tema: AppTheme.dark);
    r(0).ficarPronto();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Vídeo de Pescador 0'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Abrir o perfil de Pescador 0'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Curtir, 0 curtidas$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Comentários, 0 comentários$')),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantica.dispose();
  });
}
