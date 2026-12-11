import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/core/theme/theme_provider.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository_mock.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/configuracoes/presentation/configuracoes_page.dart';
import 'package:pesque_fale_app/features/configuracoes/providers/preferencias_provider.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/status_sugestao.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/minhas_sugestoes_page.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/widgets/botao_sugerir_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/minhas_sugestoes_provider.dart';
import 'package:pesque_fale_app/shared/widgets/imagem_placeholder.dart';

import '../../auth/support/fake_token_storage.dart';
import '../support/fake_sugestoes_ponto_repository.dart';

final _pendente = SugestaoPonto(
  id: 'p',
  nome: 'Lagoa do Sol',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.lago,
  criadoEm: DateTime.now().subtract(const Duration(days: 2)),
);

const _aprovada = SugestaoPonto(
  id: 'a',
  nome: 'Rio Claro',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Araraquara',
  estado: 'SP',
  tipo: TipoPonto.rio,
  status: StatusSugestao.aprovada,
  pontoId: 'ponto-9',
  fotoUrl: 'https://res.cloudinary.com/teste/image/upload/v1/a.jpg',
);

const _rejeitada = SugestaoPonto(
  id: 'r',
  nome: 'Represa Velha',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.represa,
  status: StatusSugestao.rejeitada,
  motivoRejeicao: 'Já existe no app.',
);

const _rejeitadaSemMotivo = SugestaoPonto(
  id: 'r2',
  nome: 'Mar Azul',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Santos',
  estado: 'SP',
  tipo: TipoPonto.mar,
  status: StatusSugestao.rejeitada,
);

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeSugestoesPontoRepository repo;
  late List<(String, Object?)> rotas;
  Object? resultadoSugerir;

  setUp(() {
    repo = FakeSugestoesPontoRepository();
    rotas = [];
    resultadoSugerir = null;
  });

  Future<MinhasSugestoesProvider> abrir(
    WidgetTester tester, {
    ThemeData? tema,
    int porPagina = 20,
  }) async {
    final provider = MinhasSugestoesProvider(
      repository: repo,
      porPagina: porPagina,
    );
    unawaited(provider.carregarInicial());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: tema ?? AppTheme.light,
          onGenerateRoute: (settings) {
            rotas.add((settings.name!, settings.arguments));
            return MaterialPageRoute<Object>(
              builder: (context) => Scaffold(
                appBar: AppBar(title: Text('rota ${settings.name}')),
                body: TextButton(
                  onPressed: () => Navigator.of(context).pop(resultadoSugerir),
                  child: const Text('fechar'),
                ),
              ),
            );
          },
          home: const MinhasSugestoesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  for (final (nome, tema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    testWidgets(
      'tema $nome: os três selos sem overflow em 360x640 e fonte 1.3',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        repo.minhas = [_pendente, _aprovada, _rejeitada];

        await abrir(tester, tema: tema());

        expect(tester.takeException(), isNull);
        expect(find.text('Em análise'), findsOneWidget);
        expect(find.text('Aprovada'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Não aprovada'), 200);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('mostra carregando enquanto a lista não chega', (tester) async {
    repo.pendente = Completer<void>();

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            MinhasSugestoesProvider(repository: repo)..carregarInicial(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MinhasSugestoesPage(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.pendente!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cada status mostra a explicação certa', (tester) async {
    repo.minhas = [_pendente, _rejeitada, _rejeitadaSemMotivo];

    await abrir(tester);

    expect(
      find.text('A equipe ainda vai analisar este local.'),
      findsOneWidget,
    );
    expect(find.text('Enviada há 2 dias'), findsOneWidget);
    expect(find.text('Motivo: Já existe no app.'), findsOneWidget);
    expect(find.text('A equipe não informou o motivo.'), findsOneWidget);
    expect(find.text('Ver o ponto'), findsNothing);
  });

  testWidgets('sugestão aprovada abre o ponto criado', (tester) async {
    repo.minhas = [_aprovada];

    await abrir(tester);
    await tester.tap(find.text('Ver o ponto'));
    await tester.pumpAndSettle();

    expect(rotas.single, ('/pontos', 'ponto-9'));
  });

  testWidgets('foto que não carrega mostra o aviso de imagem', (tester) async {
    repo.minhas = [_aprovada];

    await abrir(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(ImagemIndisponivel), findsOneWidget);
  });

  group('lista vazia', () {
    testWidgets('convida a sugerir um ponto', (tester) async {
      await abrir(tester);

      expect(find.text('Você ainda não sugeriu nenhum ponto.'), findsOneWidget);
      expect(find.byType(BotaoSugerirPonto), findsOneWidget);
    });

    testWidgets('depois de enviar uma sugestão, a lista recarrega', (
      tester,
    ) async {
      await abrir(tester);
      final antes = repo.chamadasMinhas.length;
      repo.minhas = [_pendente];
      resultadoSugerir = _pendente;

      await tester.tap(find.byType(BotaoSugerirPonto));
      await tester.pumpAndSettle();
      expect(rotas.single.$1, BotaoSugerirPonto.rota);
      await tester.tap(find.text('fechar'));
      await tester.pumpAndSettle();

      expect(repo.chamadasMinhas.length, antes + 1);
      expect(find.text('Lagoa do Sol'), findsOneWidget);
    });

    testWidgets('voltar sem enviar não recarrega', (tester) async {
      await abrir(tester);
      final antes = repo.chamadasMinhas.length;

      await tester.tap(find.byType(BotaoSugerirPonto));
      await tester.pumpAndSettle();
      await tester.tap(find.text('fechar'));
      await tester.pumpAndSettle();

      expect(repo.chamadasMinhas.length, antes);
    });
  });

  testWidgets('erro mostra a mensagem e tenta de novo', (tester) async {
    repo.erroLista = const SugestoesSemConexaoException();

    await abrir(tester);
    expect(find.text('Sem conexão com o servidor.'), findsOneWidget);

    repo.erroLista = null;
    repo.minhas = [_pendente];
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('Lagoa do Sol'), findsOneWidget);
  });

  testWidgets('puxar para atualizar com erro mantém a lista e avisa', (
    tester,
  ) async {
    repo.minhas = [_pendente];
    await abrir(tester);
    repo.erroLista = const SugestoesSemConexaoException();

    await tester.fling(find.text('Lagoa do Sol'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Lagoa do Sol'), findsOneWidget);
    expect(find.text('Sem conexão com o servidor.'), findsOneWidget);
  });

  testWidgets('rolar até o fim busca a próxima página', (tester) async {
    repo.minhas = [for (var i = 1; i <= 7; i++) sugestaoTeste('s$i')];

    final provider = await abrir(tester, porPagina: 5);
    expect(provider.itens, hasLength(5));

    await tester.scrollUntilVisible(find.text('Sugestão s7'), 300);
    await tester.pumpAndSettle();

    expect(repo.chamadasMinhas, [(1, 5), (2, 5)]);
    expect(provider.itens, hasLength(7));
  });

  testWidgets('Configurações tem o atalho para Minhas sugestões', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final rotasConfig = <String>[];
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => PreferenciasProvider()),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(
              repository: AuthRepositoryMock(tokenStorage: FakeTokenStorage()),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          onGenerateRoute: (settings) {
            rotasConfig.add(settings.name!);
            return MaterialPageRoute<void>(builder: (_) => const Scaffold());
          },
          home: const ConfiguracoesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Minhas sugestões de ponto'),
      200,
    );
    expect(find.text('PONTOS DE PESCA'), findsOneWidget);
    await tester.tap(find.text('Minhas sugestões de ponto'));
    await tester.pumpAndSettle();

    expect(rotasConfig, [MinhasSugestoesPage.rota]);
  });
}
