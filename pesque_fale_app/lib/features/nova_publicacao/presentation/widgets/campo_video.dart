import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../videos/domain/video_escolhido.dart';

class CampoVideo extends StatelessWidget {
  const CampoVideo({
    super.key,
    required this.video,
    required this.onEscolher,
    required this.onRemover,
    this.habilitado = true,
    this.lendo = false,
  });

  final VideoEscolhido? video;
  final VoidCallback onEscolher;
  final VoidCallback onRemover;
  final bool habilitado;
  final bool lendo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final escolhido = video;

    if (escolhido != null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.xxs,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: AppRadius.mdRadius,
          color: colors.surfaceVariant,
        ),
        child: Row(
          children: [
            Icon(Icons.movie_outlined, size: 36, color: colors.primaryAccent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vídeo escolhido',
                    style: textos.titleSmall?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    escolhido.resumo,
                    style: textos.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: habilitado ? onRemover : null,
              tooltip: 'Remover vídeo',
              color: colors.textSecondary,
              style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Escolher um vídeo',
      excludeSemantics: true,
      child: InkWell(
        onTap: habilitado && !lendo ? onEscolher : null,
        borderRadius: AppRadius.mdRadius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 160),
          padding: const EdgeInsets.all(AppSpacing.md),
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            borderRadius: AppRadius.mdRadius,
            color: colors.surfaceVariant.withValues(alpha: 0.3),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (lendo)
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(color: colors.primaryAccent),
                )
              else
                Icon(
                  Icons.video_library_outlined,
                  size: 40,
                  color: colors.textSecondary,
                ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                lendo ? 'Lendo o vídeo…' : 'Toque para escolher um vídeo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Até ${VideoEscolhido.duracaoMaxima} segundos e 100 MB',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
