import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/pesquisa/data/pontos_repository.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/filtros_locais.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';
import 'package:pesque_fale_app/features/pesquisa/presentation/tabs/locais_tab.dart';
import 'package:pesque_fale_app/features/pesquisa/providers/pesquisa_locais_provider.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/presentation/widgets/botao_sugerir_ponto.dart';

class _PontosVazios implements PontosRepository {
  @override
  Future<List<Ponto>> buscar({
    required FiltrosLocais filtros,
    double? lat,
    double? lng,
    bool incluirDistancia = false,
    String? ordem,
  }) async => const [];

  @override
  Future<Ponto> buscarPorId(String id) => throw UnimplementedError();
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<PesquisaLocaisProvider> abrirLocais(WidgetTester tester) async {
    final provider = PesquisaLocaisProvider(repository: _PontosVazios());
    await provider.recarregar();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light,
          onGenerateRoute: (settings) => settings.name == BotaoSugerirPonto.rota
              ? MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Tela de sugerir')),
                  ),
                )
              : null,
          home: const Scaffold(body: LocaisTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return provider;
  }

  testWidgets('aba Locais mostra o botão no topo e no estado vazio', (
    tester,
  ) async {
    await abrirLocais(tester);

    expect(find.byType(BotaoSugerirPonto), findsNWidgets(2));
    expect(find.text('Conhece um lugar que não está aqui?'), findsOneWidget);
  });

  testWidgets('o botão abre a tela de sugerir um ponto', (tester) async {
    await abrirLocais(tester);

    await tester.tap(find.byType(BotaoSugerirPonto).first);
    await tester.pumpAndSettle();

    expect(find.text('Tela de sugerir'), findsOneWidget);
  });

  testWidgets('o botão tem alvo de toque de 48 dp', (tester) async {
    await abrirLocais(tester);

    for (final elemento in find.byType(BotaoSugerirPonto).evaluate()) {
      final tamanho = tester.getSize(find.byWidget(elemento.widget));
      expect(tamanho.height, greaterThanOrEqualTo(48));
    }
  });
}
