import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/shared/widgets/confirmacao_sheet.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<AppColors> abrir(
    WidgetTester tester, {
    required ThemeData tema,
    bool? destrutiva,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tema,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => destrutiva == null
                  ? ConfirmacaoSheet.show(
                      context,
                      titulo: 'Título',
                      mensagem: 'Mensagem',
                      confirmar: 'Confirmar',
                      iconeConfirmar: Icons.check,
                      cancelar: 'Cancelar',
                    )
                  : ConfirmacaoSheet.show(
                      context,
                      titulo: 'Título',
                      mensagem: 'Mensagem',
                      confirmar: 'Confirmar',
                      iconeConfirmar: Icons.check,
                      cancelar: 'Cancelar',
                      destrutiva: destrutiva,
                    ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return tema.extension<AppColors>()!;
  }

  Color? corDoTexto(WidgetTester tester) =>
      tester.widget<Text>(find.text('Confirmar')).style?.color;

  Color? corDoIcone(WidgetTester tester) =>
      tester.widget<Icon>(find.byIcon(Icons.check)).color;

  for (final (nomeTema, criarTema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    group('tema $nomeTema', () {
      testWidgets('por padrão o confirmar usa a cor de perigo', (tester) async {
        final colors = await abrir(tester, tema: criarTema());

        expect(corDoTexto(tester), colors.danger);
        expect(corDoIcone(tester), colors.danger);
      });

      testWidgets('não destrutiva usa as cores normais do tema', (
        tester,
      ) async {
        final colors = await abrir(
          tester,
          tema: criarTema(),
          destrutiva: false,
        );

        expect(corDoTexto(tester), colors.textPrimary);
        expect(corDoIcone(tester), colors.primaryAccent);
        expect(corDoTexto(tester), isNot(colors.danger));
        expect(corDoIcone(tester), isNot(colors.danger));
      });
    });
  }
}
