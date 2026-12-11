import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/app_mapas.dart';

class ComoChegarSheet {
  ComoChegarSheet._();

  static Future<AppMapas?> show(BuildContext context) {
    return showModalBottomSheet<AppMapas>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => const _ConteudoSheet(),
    );
  }
}

class _ConteudoSheet extends StatelessWidget {
  const _ConteudoSheet();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(
                top: AppSpacing.xs,
                bottom: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: AppRadius.smRadius,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Text(
              'Abrir a rota no aplicativo',
              style: textTheme.titleMedium?.copyWith(color: colors.textPrimary),
            ),
          ),
          for (final app in AppMapas.values)
            ListTile(
              key: ValueKey('como-chegar-${app.name}'),
              minTileHeight: 56,
              leading: Icon(
                app == AppMapas.googleMaps
                    ? Icons.map_outlined
                    : Icons.navigation_outlined,
                color: colors.primaryAccent,
              ),
              title: Text(app.nome),
              onTap: () => Navigator.pop(context, app),
            ),
        ],
      ),
    );
  }
}
