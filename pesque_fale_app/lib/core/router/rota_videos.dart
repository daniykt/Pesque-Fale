import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/feed/domain/publicacao.dart';
import '../../features/feed/providers/publicacoes_store.dart';
import '../../features/videos/data/reprodutor_video_player.dart';
import '../../features/videos/data/videos_repository.dart';
import '../../features/videos/domain/reprodutor_video.dart';
import '../../features/videos/presentation/videos_page.dart';
import '../../features/videos/providers/reproducao_videos.dart';
import '../../features/videos/providers/videos_provider.dart';

const rotaVideosNome = '/videos';

Route<dynamic>? rotaVideos(
  RouteSettings settings, {
  CriarReprodutor? criarReprodutor,
}) {
  if (settings.name != rotaVideosNome) return null;
  final args = settings.arguments;

  return MaterialPageRoute(
    settings: settings,
    builder: (context) => MultiProvider(
      providers: [
        ChangeNotifierProvider<VideosProvider>(
          create: (ctx) => VideosProvider(
            repository: ctx.read<VideosRepository>(),
            store: ctx.read<PublicacoesStore>(),
            inicial: args is Publicacao ? args : null,
          )..carregar(),
        ),
        ChangeNotifierProvider<ReproducaoVideos>(
          create: (_) => ReproducaoVideos(
            criar: criarReprodutor ?? ReprodutorVideoPlayer.new,
          ),
        ),
      ],
      child: const VideosPage(),
    ),
  );
}
