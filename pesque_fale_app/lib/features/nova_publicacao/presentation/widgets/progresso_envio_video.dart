import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

class ProgressoEnvioVideo extends StatelessWidget {
  const ProgressoEnvioVideo({
    super.key,
    required this.progresso,
    required this.conferindo,
    required this.onCancelar,
  });

  final double progresso;
  final bool conferindo;
  final VoidCallback? onCancelar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final porcento = (progresso * 100).clamp(0, 100).floor();
    final texto = conferindo
        ? 'Conferindo o vídeo…'
        : 'Enviando o vídeo… $porcento%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            texto,
            style: textos.bodyLarge?.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: AppRadius.pillRadius,
          child: LinearProgressIndicator(
            value: conferindo ? null : progresso,
            minHeight: 8,
            color: colors.primaryAccent,
            backgroundColor: colors.surfaceVariant,
            semanticsLabel: 'Envio do vídeo',
            semanticsValue: conferindo ? null : '$porcento%',
          ),
        ),
        if (onCancelar != null) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: onCancelar,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.primaryAccent,
              side: BorderSide(color: colors.primaryAccent),
              minimumSize: const Size(0, 48),
            ),
            icon: const Icon(Icons.close),
            label: const Text('Cancelar envio'),
          ),
        ],
      ],
    );
  }
}
