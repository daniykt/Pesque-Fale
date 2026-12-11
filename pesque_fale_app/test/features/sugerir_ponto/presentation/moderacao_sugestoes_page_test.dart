import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/core/theme/theme_provider.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository_mock.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/configuracoes/presentation/configuracoes_page.dart';
import 'package:pesque_fale_app/features/configuracoes/providers/preferencias_provider.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/usuario_resumo.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/moderacao_sugestoes_page.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/widgets/moderacao_card.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/moderacao_sugestoes_provider.dart';

import '../../auth/support/fake_token_storage.dart';
import '../support/fake_sugestoes_ponto_repository.dart';

const _completa = SugestaoPonto(
  id: 'c',
  nome: 'Pesqueiro do Zé',
  descricao: 'Tem tilápia e pacu. Estacionamento na entrada.',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.pesqueiro,
  fotoUrl: 'https://res.cloudinary.com/teste/image/upload/v1/c.jpg',
  sugeridoPor: UsuarioResumo(id: 'u1', nome: 'Ana Pescadora', username: 'ana'),
);

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeSugestoesPontoRepository repo;

  setUp(() {
    repo = FakeSugestoesPontoRepository();
  });

  Future<ModeracaoSugestoesProvider> abrir(
    WidgetTester tester, {
    ThemeData? tema,
  }) async {
    final provider = ModeracaoSugestoesProvider(repository: repo);
    unawaited(provider.carregarInicial());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: tema ?? AppTheme.light,
          home: const ModeracaoSugestoesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  Finder naSheet(String texto) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(texto));

  Finder noCartao(String texto) => find.descendant(
    of: find.byType(ModeracaoCard),
    matching: find.text(texto),
  );

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    await tester.ensureVisible(alvo);
    await tester.pumpAndSettle();
    await tester.tap(alvo);
    await tester.pumpAndSettle();
  }

  for (final (nome, tema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    testWidgets(
      'tema $nome: cartão completo sem overflow em 360x640 e fonte 1.3',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        repo.fila = [_completa];

        await abrir(tester, tema: tema());

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(noCartao('Aprovar'), 200);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('mostra foto, dados, quem sugeriu e o mapa com o pino', (
    tester,
  ) async {
    repo.fila = [_completa, sugestaoTeste('s2')];

    await abrir(tester);

    expect(find.text('2 sugestões aguardando análise'), findsOneWidget);
    expect(find.text('Pesqueiro do Zé'), findsOneWidget);
    expect(find.text('Pesqueiro · Matão-SP'), findsOneWidget);
    expect(find.text('Sugerido por Ana Pescadora (@ana)'), findsOneWidget);
    expect(
      find.text('Tem tilápia e pacu. Estacionamento na entrada.'),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsWidgets);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('fila vazia avisa que não há nada para analisar', (tester) async {
    await abrir(tester);

    expect(find.text('Nenhuma sugestão aguardando análise.'), findsOneWidget);
  });

  testWidgets('fila vazia: puxar para atualizar busca de novo', (tester) async {
    await abrir(tester);
    expect(repo.chamadasFila, hasLength(1));

    repo.fila = [sugestaoTeste('s1')];
    await tester.fling(
      find.text('Nenhuma sugestão aguardando análise.'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(repo.chamadasFila, hasLength(2));
    expect(find.text('Sugestão s1'), findsOneWidget);
    expect(find.text('1 sugestão aguardando análise'), findsOneWidget);
  });

  testWidgets('a fila monta os cartões sob demanda', (tester) async {
    repo.fila = sugestoesNumeradas(20);

    await abrir(tester);

    final lista = tester.widget<ListView>(find.byType(ListView));
    expect(lista.childrenDelegate, isA<SliverChildBuilderDelegate>());
    expect(find.byType(ModeracaoCard).evaluate().length, lessThan(20));
  });

  testWidgets('quem não é admin vê o aviso da API e pode tentar de novo', (
    tester,
  ) async {
    repo.erroLista = const SugestoesSemPermissaoException();

    await abrir(tester);
    expect(find.text('Só administradores podem fazer isso.'), findsOneWidget);

    repo.erroLista = null;
    repo.fila = [sugestaoTeste('s1')];
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('Sugestão s1'), findsOneWidget);
  });

  group('aprovar', () {
    testWidgets('pede confirmação numa folha que não é vermelha', (
      tester,
    ) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);

      await tocar(tester, noCartao('Aprovar'));

      expect(find.text('Aprovar "Sugestão s1"?'), findsOneWidget);
      final colors = AppTheme.light.extension<AppColors>()!;
      final icone = tester.widget<Icon>(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byIcon(Icons.check),
        ),
      );
      expect(icone.color, colors.primaryAccent);
      expect(icone.color, isNot(colors.danger));
      await tocar(tester, naSheet('Voltar'));
      expect(repo.moderacoes, isEmpty);
      expect(find.text('Sugestão s1'), findsOneWidget);
    });

    testWidgets('confirmado, tira o cartão e avisa', (tester) async {
      repo.fila = [sugestaoTeste('s1'), sugestaoTeste('s2')];
      await abrir(tester);

      await tocar(tester, noCartao('Aprovar').first);
      await tocar(tester, naSheet('Aprovar'));

      expect(repo.moderacoes, [('aprovar', 's1', null)]);
      expect(find.text('Sugestão s1'), findsNothing);
      expect(find.text('1 sugestão aguardando análise'), findsOneWidget);
      expect(
        find.text('Sugestão aprovada. O local já aparece na busca.'),
        findsOneWidget,
      );
    });

    testWidgets('enquanto a API responde, o cartão mostra progresso', (
      tester,
    ) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);
      repo.pendente = Completer<void>();

      await tocar(tester, noCartao('Aprovar'));
      await tester.tap(naSheet('Aprovar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(noCartao('Aprovar'), findsNothing);
      expect(noCartao('Rejeitar'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ModeracaoCard),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      repo.pendente!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('já analisada por outro admin: sai da fila e avisa', (
      tester,
    ) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);
      repo.erroModeracao = const SugestaoJaModeradaException();

      await tocar(tester, noCartao('Aprovar'));
      await tocar(tester, naSheet('Aprovar'));

      expect(find.text('Sugestão s1'), findsNothing);
      expect(find.text('Esta sugestão já foi analisada.'), findsOneWidget);
    });

    testWidgets('sem conexão: o cartão continua e avisa', (tester) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);
      repo.erroModeracao = const SugestoesSemConexaoException();

      await tocar(tester, noCartao('Aprovar'));
      await tocar(tester, naSheet('Aprovar'));

      expect(find.text('Sugestão s1'), findsOneWidget);
      expect(find.text('Sem conexão com o servidor.'), findsOneWidget);
    });
  });

  group('rejeitar', () {
    testWidgets('com motivo, manda o motivo limpo', (tester) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);

      await tocar(tester, noCartao('Rejeitar'));
      expect(find.text('Não aprovar "Sugestão s1"?'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('campo-motivo')),
        '  Já existe no app.  ',
      );
      await tocar(tester, find.text('Não aprovar'));

      expect(repo.moderacoes, [('rejeitar', 's1', 'Já existe no app.')]);
      expect(find.text('Sugestão s1'), findsNothing);
      expect(find.text('Sugestão marcada como não aprovada.'), findsOneWidget);
    });

    testWidgets('sem motivo, manda nulo', (tester) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);

      await tocar(tester, noCartao('Rejeitar'));
      await tester.enterText(find.byKey(const ValueKey('campo-motivo')), '   ');
      await tocar(tester, find.text('Não aprovar'));

      expect(repo.moderacoes, [('rejeitar', 's1', null)]);
    });

    testWidgets('voltar não rejeita', (tester) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);

      await tocar(tester, noCartao('Rejeitar'));
      await tocar(tester, find.text('Voltar'));

      expect(repo.moderacoes, isEmpty);
      expect(find.text('Sugestão s1'), findsOneWidget);
    });

    testWidgets('o motivo aceita até 500 caracteres', (tester) async {
      repo.fila = [sugestaoTeste('s1')];
      await abrir(tester);

      await tocar(tester, noCartao('Rejeitar'));
      await tester.enterText(
        find.byKey(const ValueKey('campo-motivo')),
        'x' * 600,
      );
      await tocar(tester, find.text('Não aprovar'));

      expect(repo.moderacoes.single.$3, hasLength(500));
    });
  });

  group('Configurações', () {
    Future<List<String>> abrirConfiguracoes(
      WidgetTester tester, {
      required String role,
    }) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final rotas = <String>[];
      final auth =
          AuthProvider(
            repository: AuthRepositoryMock(tokenStorage: FakeTokenStorage()),
          )..atualizarUsuario(
            Usuario(
              id: 'u',
              nome: 'Ana',
              email: 'a@teste.com',
              onboardingConcluido: true,
              role: role,
            ),
          );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => PreferenciasProvider()),
            ChangeNotifierProvider.value(value: auth),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            onGenerateRoute: (settings) {
              rotas.add(settings.name!);
              return MaterialPageRoute<void>(builder: (_) => const Scaffold());
            },
            home: const ConfiguracoesPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return rotas;
    }

    testWidgets('admin vê Moderação logo abaixo de Pontos de pesca', (
      tester,
    ) async {
      final rotas = await abrirConfiguracoes(tester, role: 'admin');

      final pontos = tester.getTopLeft(find.text('PONTOS DE PESCA')).dy;
      final moderacao = tester.getTopLeft(find.text('MODERAÇÃO')).dy;
      final sobre = tester.getTopLeft(find.text('SOBRE')).dy;
      expect(pontos, lessThan(moderacao));
      expect(moderacao, lessThan(sobre));

      await tester.tap(find.text('Sugestões de pontos'));
      await tester.pumpAndSettle();
      expect(rotas, [ModeracaoSugestoesPage.rota]);
    });

    testWidgets('usuário comum não vê Moderação', (tester) async {
      await abrirConfiguracoes(tester, role: 'usuario');

      expect(find.text('MODERAÇÃO'), findsNothing);
      expect(find.text('Sugestões de pontos'), findsNothing);
    });
  });
}
