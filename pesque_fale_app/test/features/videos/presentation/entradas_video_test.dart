import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pesque_fale_app/core/router/rota_videos.dart';
import 'package:pesque_fale_app/core/theme/app_theme.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/presentation/widgets/publicacao_card.dart';
import 'package:pesque_fale_app/features/feed/presentation/widgets/publicar_header_bar.dart';
import 'package:pesque_fale_app/features/perfil/presentation/widgets/galeria_perfil.dart';
import 'package:pesque_fale_app/features/videos/presentation/widgets/capa_video.dart';
import 'package:pesque_fale_app/features/visualizacao_post/presentation/widgets/foto_publicacao.dart';
import 'package:provider/provider.dart';

import '../support/videos_repository_falso.dart';

class _AuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _pixel = MemoryImage(
  Uint8List.fromList(const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0xF8,
    0x0F,
    0x00,
    0x00,
    0x01,
    0x01,
    0x00,
    0x05,
    0x18,
    0xD8,
    0x4D,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]),
);

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  late List<RouteSettings> abertas;

  setUp(() => abertas = []);

  Widget app(Widget filho, {ThemeData? tema}) => ChangeNotifierProvider(
    create: (_) => AuthProvider(repository: _AuthRepository()),
    child: MaterialApp(
      theme: tema ?? AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: filho)),
      onGenerateRoute: (settings) {
        abertas.add(settings);
        return MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('vídeos')),
        );
      },
    ),
  );

  group('CapaVideo', () {
    test('formata a duração em minutos e segundos', () {
      expect(CapaVideo.duracaoFormatada(12.4), '0:12');
      expect(CapaVideo.duracaoFormatada(29.6), '0:30');
      expect(CapaVideo.duracaoFormatada(75), '1:15');
      expect(CapaVideo.duracaoFormatada(null), '');
      expect(CapaVideo.duracaoFormatada(0), '');
    });

    testWidgets('mostra o play e a duração e abre a página de vídeos', (
      tester,
    ) async {
      final video = videoDeTeste(3);
      await tester.pumpWidget(
        app(CapaVideo(publicacao: video, imagem: _pixel)),
      );

      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.text('0:12'), findsOneWidget);
      expect(find.bySemanticsLabel('Assistir ao vídeo'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('capa-video')));
      await tester.pumpAndSettle();

      expect(abertas.single.name, rotaVideosNome);
      expect(abertas.single.arguments, same(video));
    });

    testWidgets('capa que não carrega não quebra a tela', (tester) async {
      await tester.pumpWidget(
        app(CapaVideo(publicacao: videoDeTeste(1)), tema: AppTheme.dark),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });
  });

  group('PublicacaoCard', () {
    testWidgets('vídeo mostra a capa com play no lugar da foto', (
      tester,
    ) async {
      await tester.pumpWidget(app(PublicacaoCard(publicacao: videoDeTeste(0))));

      expect(find.byType(CapaVideo), findsOneWidget);
      expect(find.byType(FotoPublicacao), findsNothing);
    });

    testWidgets('foto continua com a FotoPublicacao', (tester) async {
      final data = DateTime(2026, 12, 11);
      await tester.pumpWidget(
        app(
          PublicacaoCard(
            publicacao: Publicacao(
              id: 'f1',
              autorId: 'a',
              autorNome: 'Ana',
              imagemUrl: 'https://res.cloudinary.com/c/image/upload/v1/f.jpg',
              criadoEm: data,
              atualizadoEm: data,
            ),
          ),
        ),
      );

      expect(find.byType(FotoPublicacao), findsOneWidget);
      expect(find.byType(CapaVideo), findsNothing);
    });
  });

  testWidgets('o botão Vídeos do cabeçalho do feed abre a página', (
    tester,
  ) async {
    await tester.pumpWidget(app(const PublicarHeaderBar()));

    final botao = find.byTooltip('Vídeos');
    expect(botao, findsOneWidget);
    expect(tester.getSize(botao).height, greaterThanOrEqualTo(48));

    await tester.tap(botao);
    await tester.pumpAndSettle();

    expect(abertas.single.name, rotaVideosNome);
    expect(abertas.single.arguments, isNull);
  });

  group('GaleriaPerfil', () {
    test('o rótulo diz que é vídeo', () {
      expect(
        rotuloItemGaleria(videoDeTeste(0), posicao: 1, total: 3),
        'Abrir vídeo 1 de 3',
      );
      expect(
        rotuloItemGaleria(
          videoDeTeste(0, descricao: 'Tucunaré'),
          posicao: 1,
          total: 3,
        ),
        'Abrir vídeo: Tucunaré',
      );
    });

    testWidgets('vídeo tem o ícone de play na miniatura; foto não', (
      tester,
    ) async {
      final data = DateTime(2026, 12, 11);
      await tester.pumpWidget(
        app(
          GaleriaPerfil(
            isOwnProfile: false,
            publicacoes: [
              videoDeTeste(0),
              Publicacao(
                id: 'f1',
                autorId: 'a',
                autorNome: 'Ana',
                imagemUrl: 'https://res.cloudinary.com/c/image/upload/v1/f.jpg',
                criadoEm: data,
                atualizadoEm: data,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('icone-video')), findsOneWidget);
    });
  });
}
