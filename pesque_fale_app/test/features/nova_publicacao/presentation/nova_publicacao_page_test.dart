import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/nova_publicacao/presentation/nova_publicacao_page.dart';
import 'package:pesque_fale_app/features/nova_publicacao/presentation/widgets/sugestao_ponto.dart';
import 'package:pesque_fale_app/features/nova_publicacao/providers/nova_publicacao_provider.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';

import '../support/fakes_nova_publicacao.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<NovaPublicacaoProvider> montar(
    WidgetTester tester, {
    Ponto? sugerido,
  }) async {
    final provider = novaPublicacaoProvider(
      auth: await authLogado(),
      sugestao: FakeSugestaoPontoService(Future.value(sugerido)),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChangeNotifierProvider.value(
          value: provider,
          child: const NovaPublicacaoPage(),
        ),
      ),
    );
    await provider.carregarSugestao();
    await tester.pump();
    return provider;
  }

  testWidgets('usar a sugestão preenche o Local e o cartão some', (
    tester,
  ) async {
    final provider = await montar(tester, sugerido: pontoProximo);

    expect(find.byType(SugestaoPonto), findsOneWidget);
    expect(find.text('Toque para escolher um ponto'), findsOneWidget);

    await tester.tap(find.text('Usar este ponto'));
    await tester.pump();

    expect(find.byType(SugestaoPonto), findsNothing);
    expect(find.text('Toque para escolher um ponto'), findsNothing);
    expect(find.text('Pesqueiro Bom Retiro'), findsOneWidget);
    expect(find.text('Trocar'), findsOneWidget);
    expect(provider.pontoSelecionado, same(pontoProximo));
  });

  testWidgets('sem sugestão o campo Local fica como antes', (tester) async {
    await montar(tester);

    expect(find.byType(SugestaoPonto), findsNothing);
    expect(find.text('Toque para escolher um ponto'), findsOneWidget);
  });
}
