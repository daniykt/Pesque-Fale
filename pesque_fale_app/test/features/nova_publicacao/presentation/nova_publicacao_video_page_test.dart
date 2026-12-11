import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/nova_publicacao/presentation/nova_publicacao_page.dart';
import 'package:pesque_fale_app/features/nova_publicacao/providers/nova_publicacao_provider.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/domain/video_escolhido.dart';
import 'package:provider/provider.dart';

import '../support/fakes_nova_publicacao.dart';
import '../support/videos_envio_falso.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late VideosEnvioFalso videos;
  late VideoEscolhido? proximoVideo;

  setUp(() {
    videos = VideosEnvioFalso();
    proximoVideo = videoEscolhido();
  });

  Future<NovaPublicacaoProvider> montar(
    WidgetTester tester, {
    ThemeData? tema,
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = novaPublicacaoProvider(
      auth: await authLogado(),
      videos: videos,
      agora: () => DateTime(2026, 12, 11, 14),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: tema ?? AppTheme.light,
        home: ChangeNotifierProvider.value(
          value: provider,
          child: NovaPublicacaoPage(escolherVideo: () async => proximoVideo),
        ),
      ),
    );
    return provider;
  }

  Future<void> escolherVideo(WidgetTester tester) async {
    await tester.tap(find.text('Vídeo'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Escolher um vídeo'));
    await tester.pump();
  }

  testWidgets('Vídeo troca o campo e mostra duração e tamanho', (tester) async {
    final provider = await montar(tester);
    expect(find.text('Clique para adicionar uma foto'), findsOneWidget);

    await escolherVideo(tester);

    expect(provider.tipoMidia, TipoMidia.video);
    expect(find.text('Clique para adicionar uma foto'), findsNothing);
    expect(find.text('Vídeo escolhido'), findsOneWidget);
    expect(find.text('0:12 · 8,0 MB'), findsOneWidget);

    await tester.tap(find.byTooltip('Remover vídeo'));
    await tester.pump();
    expect(find.text('Toque para escolher um vídeo'), findsOneWidget);
    expect(find.text('Até 30 segundos e 100 MB'), findsOneWidget);
  });

  testWidgets('vídeo longo é recusado antes do envio', (tester) async {
    proximoVideo = videoEscolhido(duracao: 42);
    final provider = await montar(tester);

    await escolherVideo(tester);

    expect(
      find.text('O vídeo deve ter no máximo 30 segundos.'),
      findsOneWidget,
    );
    expect(provider.video, isNull);
    expect(videos.assinaturas, isEmpty);
  });

  testWidgets('mostra o progresso e cancela o envio', (tester) async {
    final provider = await montar(tester);
    await escolherVideo(tester);
    provider.setPonto(pontoTeste);
    videos
      ..progressos = const [0.5]
      ..segurarEnvio = Completer<void>();
    await tester.pump();

    await tester.tap(find.text('Publicar'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Enviando o vídeo… 50%'), findsOneWidget);
    expect(find.text('Cancelar envio'), findsOneWidget);

    await tester.tap(find.text('Cancelar envio'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Envio do vídeo cancelado.'), findsOneWidget);
    expect(find.text('Cancelar envio'), findsNothing);
    expect(provider.video, isNotNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('limite diário mostra a mensagem da API', (tester) async {
    final provider = await montar(tester);
    await escolherVideo(tester);
    provider.setPonto(pontoTeste);
    videos.errosAssinar.add(
      const LimiteVideosException(
        'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Publicar'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Você já publicou 3 vídeos hoje. Tente de novo amanhã.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('tema escuro e alvos de toque de 48 dp nos controles novos', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await montar(tester, tema: AppTheme.dark);
    await escolherVideo(tester);

    expect(tester.takeException(), isNull);
    for (final alvo in [
      find.text('Foto'),
      find.text('Vídeo'),
      find.byTooltip('Remover vídeo'),
    ]) {
      final caixa = find
          .ancestor(
            of: alvo,
            matching: find.byWidgetPredicate(
              (w) => w is InkWell || w is IconButton || w is TextButton,
            ),
          )
          .first;
      expect(
        tester.getSize(caixa).height,
        greaterThanOrEqualTo(48),
        reason: '$alvo',
      );
    }
    semantica.dispose();
  });
}
