import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_colors.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/shared/widgets/foto_tela_cheia.dart';
import 'package:pesque_fale_app/shared/widgets/imagem_placeholder.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const url = 'https://res.cloudinary.com/demo/image/upload/v1/chat/abc.jpg';

  Future<void> abrir(WidgetTester tester, {ThemeData? tema}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => FotoTelaCheia.abrir(context, url: url),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('mostra a foto inteira com zoom', (tester) async {
    await abrir(tester);

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.maxScale, 4);
    final imagem = tester.widget<Image>(find.byType(Image));
    expect((imagem.image as NetworkImage).url, url);
    expect(imagem.fit, BoxFit.contain);
  });

  testWidgets('fechar volta para a tela anterior', (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Fechar'));
    await tester.pumpAndSettle();

    expect(find.byType(FotoTelaCheia), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('foto que falha ao carregar mostra o fallback', (tester) async {
    await abrir(tester);

    expect(find.byType(ImagemIndisponivel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (nomeTema, criarTema) in [
    ('claro', () => AppTheme.light),
    ('escuro', () => AppTheme.dark),
  ]) {
    testWidgets('usa as cores do tema $nomeTema', (tester) async {
      final tema = criarTema();
      await abrir(tester, tema: tema);
      final colors = tema.extension<AppColors>()!;

      final scaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(FotoTelaCheia),
          matching: find.byType(Scaffold),
        ),
      );
      expect(scaffold.backgroundColor, colors.background);
      expect(tester.takeException(), isNull);
    });
  }
}
