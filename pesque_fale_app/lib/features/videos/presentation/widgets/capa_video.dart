import 'package:flutter/material.dart';

import '../../../../core/router/rota_videos.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_video_cores.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../../feed/domain/publicacao.dart';

class CapaVideo extends StatelessWidget {
  const CapaVideo({
    super.key,
    required this.publicacao,
    @visibleForTesting this.imagem,
  });

  final Publicacao publicacao;
  final ImageProvider? imagem;

  static String duracaoFormatada(double? segundos) {
    if (segundos == null || segundos <= 0) return '';
    final total = segundos.round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final url = publicacao.imagemUrl;
    final duracao = duracaoFormatada(publicacao.videoDuracao);
    final textos = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      button: true,
      label: 'Assistir ao vídeo',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppVideoCores.fundo),
            if (imagem != null || (url != null && url.isNotEmpty))
              Image(
                image:
                    imagem ??
                    NetworkImage(
                      CloudinaryUrl.otimizar(url!, largura: 1080, altura: 1080),
                    ),
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, sincrono) {
                  if (frame == null && !sincrono) {
                    return const ImagemCarregando();
                  }
                  return child;
                },
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            const Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppVideoCores.veu,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 48,
                    color: AppVideoCores.conteudo,
                  ),
                ),
              ),
            ),
            if (duracao.isNotEmpty)
              Positioned(
                right: AppSpacing.xs,
                bottom: AppSpacing.xs,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppVideoCores.veu,
                    borderRadius: AppRadius.smRadius,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxs,
                    ),
                    child: Text(
                      duracao,
                      style: textos.labelLarge?.copyWith(
                        color: AppVideoCores.conteudo,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('capa-video'),
                  onTap: () => Navigator.of(
                    context,
                  ).pushNamed(rotaVideosNome, arguments: publicacao),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
