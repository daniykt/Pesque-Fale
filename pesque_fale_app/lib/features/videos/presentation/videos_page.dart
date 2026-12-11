import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_video_cores.dart';
import '../../feed/domain/publicacao.dart';
import '../providers/reproducao_videos.dart';
import '../providers/videos_provider.dart';
import 'widgets/pagina_video.dart';

class VideosPage extends StatefulWidget {
  const VideosPage({super.key});

  @override
  State<VideosPage> createState() => _VideosPageState();
}

class _VideosPageState extends State<VideosPage> {
  final _pageController = PageController();
  late final AppLifecycleListener _ciclo;
  late final ReproducaoVideos _reproducao;
  Animation<double>? _secundaria;
  int _indice = 0;
  String? _focado;

  @override
  void initState() {
    super.initState();
    _reproducao = context.read<ReproducaoVideos>();
    _ciclo = AppLifecycleListener(onStateChange: _aoMudarCiclo);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final secundaria = ModalRoute.of(context)?.secondaryAnimation;
    if (secundaria == _secundaria) return;
    _secundaria?.removeStatusListener(_aoCobrir);
    _secundaria = secundaria?..addStatusListener(_aoCobrir);
  }

  void _aoCobrir(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      _reproducao.retomar(ReproducaoVideos.motivoRota);
    } else {
      _reproducao.suspender(ReproducaoVideos.motivoRota);
    }
  }

  void _aoMudarCiclo(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      _reproducao.retomar(ReproducaoVideos.motivoApp);
    } else {
      _reproducao.suspender(ReproducaoVideos.motivoApp);
    }
  }

  void _focarSePreciso(List<Publicacao> videos) {
    if (videos.isEmpty) return;
    final indice = _indice.clamp(0, videos.length - 1);
    final chave = [
      videos[indice].id,
      if (indice + 1 < videos.length) videos[indice + 1].id,
    ].join('|');
    if (chave == _focado) return;
    _focado = chave;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reproducao.focar(context.read<VideosProvider>().videos, indice);
    });
  }

  void _aoMudarPagina(int indice, List<Publicacao> videos) {
    _indice = indice;
    _focarSePreciso(videos);
    context.read<VideosProvider>().carregarMaisSePerto(indice);
  }

  @override
  void dispose() {
    _secundaria?.removeStatusListener(_aoCobrir);
    _ciclo.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VideosProvider>();
    final videos = provider.videos;
    _focarSePreciso(videos);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppVideoCores.fundo,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: AppVideoCores.transparente,
          foregroundColor: AppVideoCores.conteudo,
          surfaceTintColor: AppVideoCores.transparente,
          elevation: 0,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          title: const Text('Vídeos'),
        ),
        body: _corpo(context, provider, videos),
      ),
    );
  }

  Widget _corpo(
    BuildContext context,
    VideosProvider provider,
    List<Publicacao> videos,
  ) {
    final textos = Theme.of(context).textTheme;

    if (videos.isEmpty) {
      if (provider.carregando) {
        return const Center(
          child: CircularProgressIndicator(color: AppVideoCores.conteudo),
        );
      }
      final erro = provider.erro;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                erro ?? 'Ainda não há vídeos. Publique o primeiro!',
                textAlign: TextAlign.center,
                style: textos.bodyLarge?.copyWith(
                  color: AppVideoCores.conteudo,
                ),
              ),
              if (erro != null) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: provider.tentarDeNovo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppVideoCores.conteudo,
                    side: const BorderSide(color: AppVideoCores.conteudo),
                    minimumSize: const Size(0, 48),
                  ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar de novo'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return PageView.builder(
      controller: _pageController,
      scrollDirection: Axis.vertical,
      itemCount: videos.length,
      onPageChanged: (i) => _aoMudarPagina(i, videos),
      itemBuilder: (context, i) =>
          PaginaVideo(key: ValueKey(videos[i].id), publicacao: videos[i]),
    );
  }
}
