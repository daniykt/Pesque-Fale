import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/clima/data/localizacao_service.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/sugerir_ponto_page.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/sugerir_ponto_provider.dart';

import '../support/fake_sugestoes_ponto_repository.dart';
import '../support/fakes_sugerir_ponto.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late FakeSugestoesPontoRepository repo;
  late FakeLocalizacao localizacao;
  late SugerirPontoProvider provider;
  Object? resultado;

  setUp(() {
    repo = FakeSugestoesPontoRepository();
    localizacao = FakeLocalizacao();
    provider = SugerirPontoProvider(
      repository: repo,
      uploadRepository: FakeUploadImagem(),
      localizacao: localizacao,
    );
    resultado = null;
  });

  Future<void> abrir(WidgetTester tester, {ThemeData? tema}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  resultado = await Navigator.of(context).push<Object>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ChangeNotifierProvider<SugerirPontoProvider>.value(
                            value: provider,
                            child: const SugerirPontoPage(),
                          ),
                    ),
                  );
                },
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

  Future<void> tocarEnviar(WidgetTester tester) async {
    final botao = find.text('Enviar sugestão');
    await tester.ensureVisible(botao);
    await tester.pumpAndSettle();
    await tester.tap(botao);
    await tester.pumpAndSettle();
  }

  for (final (nome, tema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    testWidgets('tema $nome: abre sem overflow em 360x640 com fonte 1.3', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await abrir(tester, tema: tema());

      expect(tester.takeException(), isNull);
      expect(find.text('Sugerir um ponto'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Enviar sugestão'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('enviar vazio mostra os erros dos campos e não chama a API', (
    tester,
  ) async {
    await abrir(tester);

    await tocarEnviar(tester);

    expect(find.text('Confira os campos destacados.'), findsOneWidget);
    expect(find.text('Marque o local no mapa.'), findsOneWidget);
    expect(find.text('Escolha o estado.'), findsOneWidget);
    expect(repo.criadas, isEmpty);
  });

  testWidgets('tocar no mapa marca o local', (tester) async {
    await abrir(tester);

    await tester.ensureVisible(find.byType(FlutterMap));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FlutterMap));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(provider.temLocal, isTrue);
    expect(
      find.text('Local marcado. Toque em outro lugar do mapa para mudar.'),
      findsOneWidget,
    );
  });

  testWidgets('envio certo fecha a tela e avisa onde acompanhar', (
    tester,
  ) async {
    await abrir(tester);
    provider
      ..setNome('Lagoa Azul')
      ..setTipo(TipoPonto.lago)
      ..setCidade('Matão')
      ..setEstado('SP')
      ..marcarLocal(-21.6, -48.3);
    await tester.pumpAndSettle();

    await tocarEnviar(tester);

    expect(repo.criadas.single.nome, 'Lagoa Azul');
    expect(find.byType(SugerirPontoPage), findsNothing);
    expect(resultado, isNotNull);
    expect(find.text(SugerirPontoPage.mensagemEnviada), findsOneWidget);
  });

  testWidgets('voltar com dados preenchidos pede confirmação', (tester) async {
    await abrir(tester);
    await tester.enterText(
      find.byKey(const ValueKey('campo-nome')),
      'Rio Mogi',
    );
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Descartar a sugestão?'), findsOneWidget);
    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(find.byType(SugerirPontoPage), findsOneWidget);
  });

  testWidgets('voltar sem mexer em nada não pergunta', (tester) async {
    await abrir(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(SugerirPontoPage), findsNothing);
  });

  testWidgets('sem permissão de localização oferece abrir os ajustes', (
    tester,
  ) async {
    localizacao.resultado = const LocalizacaoIndisponivel(
      MotivoSemLocalizacao.negadaParaSempre,
    );
    await abrir(tester);

    final botao = find.text('Usar minha localização');
    await tester.ensureVisible(botao);
    await tester.pumpAndSettle();
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(
      find.text('O app não tem permissão de localização.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Abrir ajustes'));
    await tester.pumpAndSettle();
    expect(localizacao.configuracoesAbertas, [
      MotivoSemLocalizacao.negadaParaSempre,
    ]);
  });

  testWidgets('usar minha localização marca o local', (tester) async {
    await abrir(tester);

    final botao = find.text('Usar minha localização');
    await tester.ensureVisible(botao);
    await tester.pumpAndSettle();
    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(provider.latitude, -21.6);
    expect(provider.longitude, -48.3);
  });
}
