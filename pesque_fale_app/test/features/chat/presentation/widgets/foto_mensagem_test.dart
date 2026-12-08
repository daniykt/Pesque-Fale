import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/foto_mensagem.dart';
import 'package:pesque_fale_app/shared/widgets/foto_tela_cheia.dart';
import 'package:pesque_fale_app/shared/widgets/imagem_placeholder.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const url = 'https://res.cloudinary.com/demo/image/upload/v1/chat/abc.jpg';

  Future<void> montar(
    WidgetTester tester, {
    ImagemMensagem? imagem,
    ThemeData? tema,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: FotoMensagem(mensagemId: 'm1', imagem: imagem),
            ),
          ),
        ),
      ),
    );
  }

  double proporcaoMostrada(WidgetTester tester) =>
      tester.widget<AspectRatio>(find.byType(AspectRatio)).aspectRatio;

  testWidgets('pede a foto limitada a 720 px pelo Cloudinary', (tester) async {
    await montar(tester, imagem: const ImagemMensagem(url: url));

    final imagem = tester.widget<Image>(find.byType(Image)).image;
    expect(
      (imagem as NetworkImage).url,
      'https://res.cloudinary.com/demo/image/upload/'
      'c_limit,w_720,h_720,q_auto,f_auto/v1/chat/abc.jpg',
    );
  });

  testWidgets('reserva o espaço com a proporção da foto', (tester) async {
    await montar(
      tester,
      imagem: const ImagemMensagem(url: url, largura: 900, altura: 1200),
    );

    expect(proporcaoMostrada(tester), 900 / 1200);
    expect(tester.getSize(find.byType(AspectRatio)).width, 240);
  });

  testWidgets('sem dimensões usa 4:3', (tester) async {
    await montar(tester, imagem: const ImagemMensagem(url: url));

    expect(proporcaoMostrada(tester), 4 / 3);
  });

  testWidgets('foto muito alta ou muito larga fica entre 1:2 e 2:1', (
    tester,
  ) async {
    await montar(
      tester,
      imagem: const ImagemMensagem(url: url, largura: 300, altura: 1600),
    );
    expect(proporcaoMostrada(tester), 0.5);

    await montar(
      tester,
      imagem: const ImagemMensagem(url: url, largura: 1600, altura: 200),
    );
    expect(proporcaoMostrada(tester), 2.0);
  });

  testWidgets('foto que falha ao carregar mostra o fallback', (tester) async {
    await montar(tester, imagem: const ImagemMensagem(url: url));
    await tester.pumpAndSettle();

    expect(find.byType(ImagemIndisponivel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem imagem mostra o fallback e não abre nada', (tester) async {
    await montar(tester);

    expect(find.byType(ImagemIndisponivel), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.byType(FotoMensagem));
    await tester.pumpAndSettle();
    expect(find.byType(FotoTelaCheia), findsNothing);
  });

  testWidgets('tocar abre a foto em tela cheia com 1600 px', (tester) async {
    await montar(tester, imagem: const ImagemMensagem(url: url));

    await tester.tap(find.bySemanticsLabel('Foto. Toque para ampliar'));
    await tester.pumpAndSettle();

    final telaCheia = tester.widget<FotoTelaCheia>(find.byType(FotoTelaCheia));
    expect(
      telaCheia.url,
      'https://res.cloudinary.com/demo/image/upload/'
      'c_limit,w_1600,h_1600,q_auto,f_auto/v1/chat/abc.jpg',
    );
    expect(telaCheia.heroTag, 'foto-mensagem-m1');
  });

  testWidgets('funciona no tema escuro', (tester) async {
    await montar(
      tester,
      imagem: const ImagemMensagem(url: url),
      tema: AppTheme.dark,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ImagemIndisponivel), findsOneWidget);
  });
}
