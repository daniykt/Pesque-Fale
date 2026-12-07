import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/nova_publicacao/presentation/widgets/sugestao_ponto.dart';

import '../../support/fakes_nova_publicacao.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<void> montar(
    WidgetTester tester, {
    ThemeData? tema,
    VoidCallback? onUsar,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Scaffold(
          body: SugestaoPonto(ponto: pontoProximo, onUsar: onUsar ?? () {}),
        ),
      ),
    );
  }

  testWidgets('mostra o ponto, a cidade e a distância', (tester) async {
    await montar(tester);

    expect(find.text('Você está perto de:'), findsOneWidget);
    expect(find.text('Pesqueiro Bom Retiro'), findsOneWidget);
    expect(find.text('Matão-SP · 1,2 km'), findsOneWidget);
    expect(find.byIcon(Icons.place), findsOneWidget);
  });

  testWidgets('"Usar este ponto" chama o callback', (tester) async {
    var usou = 0;
    await montar(tester, onUsar: () => usou++);

    await tester.tap(find.text('Usar este ponto'));

    expect(usou, 1);
  });

  testWidgets('botão tem alvo de toque de pelo menos 48', (tester) async {
    await montar(tester);

    expect(
      tester.getSize(find.byType(OutlinedButton)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('funciona no tema escuro', (tester) async {
    await montar(tester, tema: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('Pesqueiro Bom Retiro'), findsOneWidget);
  });
}
