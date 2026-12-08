import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/previa_foto_page.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  final bytes = Uint8List.fromList([1, 2, 3]);

  Future<List<bool>> abrir(WidgetTester tester, {ThemeData? tema}) async {
    final resultados = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  resultados.add(await PreviaFotoPage.abrir(context, bytes)),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return resultados;
  }

  testWidgets('mostra a foto inteira com Cancelar e Enviar', (tester) async {
    await abrir(tester);

    expect(find.text('Enviar esta foto?'), findsOneWidget);
    final imagem = tester.widget<Image>(find.byType(Image));
    expect(imagem.fit, BoxFit.contain);
    expect((imagem.image as MemoryImage).bytes, bytes);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(find.text('Enviar'), findsOneWidget);
  });

  testWidgets('Enviar fecha e devolve true', (tester) async {
    final resultados = await abrir(tester);

    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();

    expect(resultados, [true]);
    expect(find.byType(PreviaFotoPage), findsNothing);
  });

  testWidgets('Cancelar fecha e devolve false', (tester) async {
    final resultados = await abrir(tester);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultados, [false]);
  });

  testWidgets('voltar pelo sistema devolve false', (tester) async {
    final resultados = await abrir(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(resultados, [false]);
  });

  testWidgets('bytes inválidos mostram o aviso de imagem indisponível', (
    tester,
  ) async {
    await abrir(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    expect(find.text('Imagem indisponível'), findsOneWidget);
  });

  for (final (nome, criarTema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    testWidgets('fundo segue o tema $nome', (tester) async {
      final tema = criarTema();
      await abrir(tester, tema: tema);

      final scaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(PreviaFotoPage),
          matching: find.byType(Scaffold),
        ),
      );
      expect(scaffold.backgroundColor, tema.extension<AppColors>()!.background);
    });
  }
}
