import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/chat/presentation/widgets/bolha_foto_pendente.dart';
import 'package:pesque_fale_app/features/chat/providers/envio_imagem_provider.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const textoFalha = 'Não enviada. Toque para tentar de novo';

  EnvioImagemPendente pendente({
    StatusEnvioImagem status = StatusEnvioImagem.enviando,
    String? mensagemErro,
  }) =>
      EnvioImagemPendente(
          id: 0,
          bytes: Uint8List.fromList([1, 2, 3]),
          nomeArquivo: 'foto.jpg',
        )
        ..status = status
        ..mensagemErro = mensagemErro;

  late int tentativas;
  late int descartes;

  Future<void> montar(
    WidgetTester tester,
    EnvioImagemPendente pendente, {
    ThemeData? tema,
  }) {
    tentativas = 0;
    descartes = 0;
    return tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: BolhaFotoPendente(
              pendente: pendente,
              onTentarDeNovo: () => tentativas++,
              onDescartar: () => descartes++,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> abrirOpcoes(WidgetTester tester) async {
    await tester.tap(find.text(textoFalha));
    await tester.pumpAndSettle();
  }

  testWidgets('enviando mostra a foto local com o progresso', (tester) async {
    await montar(tester, pendente());
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(textoFalha), findsNothing);
    expect(find.bySemanticsLabel('Enviando foto'), findsOneWidget);
  });

  testWidgets('não usa Hero, para não colidir com a foto enviada', (
    tester,
  ) async {
    await montar(tester, pendente());

    expect(find.byType(Hero), findsNothing);
  });

  testWidgets('enviando, tocar não abre opções', (tester) async {
    await montar(tester, pendente());

    await tester.tap(find.byType(BolhaFotoPendente));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Tentar de novo'), findsNothing);
  });

  testWidgets('com erro mostra o aviso e esconde o progresso', (tester) async {
    await montar(tester, pendente(status: StatusEnvioImagem.erro));

    expect(find.text(textoFalha), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.bySemanticsLabel('Foto não enviada. Toque para tentar de novo'),
      findsOneWidget,
    );
  });

  testWidgets('tocar no erro mostra o motivo e as opções', (tester) async {
    await montar(
      tester,
      pendente(
        status: StatusEnvioImagem.erro,
        mensagemErro: 'A foto deve ter no máximo 5 MB.',
      ),
    );

    await abrirOpcoes(tester);

    expect(find.text('A foto não foi enviada'), findsOneWidget);
    expect(find.text('A foto deve ter no máximo 5 MB.'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(find.text('Descartar'), findsOneWidget);
  });

  testWidgets('tentar de novo chama o callback', (tester) async {
    await montar(tester, pendente(status: StatusEnvioImagem.erro));
    await abrirOpcoes(tester);

    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();

    expect(tentativas, 1);
    expect(descartes, 0);
  });

  testWidgets('descartar chama o callback', (tester) async {
    await montar(tester, pendente(status: StatusEnvioImagem.erro));
    await abrirOpcoes(tester);

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(descartes, 1);
    expect(tentativas, 0);
  });

  testWidgets('fechar as opções sem escolher não faz nada', (tester) async {
    await montar(tester, pendente(status: StatusEnvioImagem.erro));
    await abrirOpcoes(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Tentar de novo'), findsNothing);
    expect(tentativas, 0);
    expect(descartes, 0);
  });

  testWidgets('funciona no tema escuro', (tester) async {
    await montar(
      tester,
      pendente(status: StatusEnvioImagem.erro),
      tema: AppTheme.dark,
    );
    await abrirOpcoes(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Descartar'), findsOneWidget);
  });
}
