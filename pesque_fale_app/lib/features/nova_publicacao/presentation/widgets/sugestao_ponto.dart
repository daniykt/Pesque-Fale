import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../pesquisa/domain/ponto.dart';

class SugestaoPonto extends StatelessWidget {
  const SugestaoPonto({super.key, required this.ponto, required this.onUsar});

  final Ponto ponto;
  final VoidCallback onUsar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final distancia = ponto.distanciaKm;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: AppRadius.mdRadius,
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.place, color: colors.primaryAccent, size: 28),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Você está perto de:',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        ponto.nome,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        [
                          '${ponto.cidade}-${ponto.estado}',
                          if (distancia != null) _formatarDistancia(distancia),
                        ].join(' · '),
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: onUsar,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.primaryAccent,
                side: BorderSide(color: colors.primaryAccent, width: 1.5),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: AppRadius.smRadius),
              ),
              child: const Text('Usar este ponto'),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatarDistancia(double km) =>
      '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}
