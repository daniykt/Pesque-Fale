import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'imagem_placeholder.dart';

class FotoTelaCheia extends StatelessWidget {
  const FotoTelaCheia({super.key, required this.url, this.heroTag});

  final String url;
  final Object? heroTag;

  static Future<void> abrir(
    BuildContext context, {
    required String url,
    Object? heroTag,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => FotoTelaCheia(url: url, heroTag: heroTag),
        transitionsBuilder: (_, animacao, _, child) =>
            FadeTransition(opacity: animacao, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final heroTag = this.heroTag;

    final Widget foto = Image.network(
      url,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progresso) => progresso == null
          ? child
          : Center(
              child: CircularProgressIndicator(color: colors.primaryAccent),
            ),
      errorBuilder: (_, _, _) => const ImagemIndisponivel(),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: heroTag == null ? foto : Hero(tag: heroTag, child: foto),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: IconButton.filledTonal(
                  tooltip: 'Fechar',
                  iconSize: 28,
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surface,
                    foregroundColor: colors.textPrimary,
                  ),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
