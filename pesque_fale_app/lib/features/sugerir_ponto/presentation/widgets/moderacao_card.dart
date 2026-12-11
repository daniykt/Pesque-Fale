import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../core/utils/tempo_relativo.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../domain/sugestao_ponto.dart';
import 'mapa_pino.dart';

class ModeracaoCard extends StatelessWidget {
  const ModeracaoCard({
    super.key,
    required this.sugestao,
    required this.moderando,
    required this.onAprovar,
    required this.onRejeitar,
  });

  final SugestaoPonto sugestao;
  final bool moderando;
  final VoidCallback onAprovar;
  final VoidCallback onRejeitar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final autor = sugestao.sugeridoPor;
    final criadoEm = sugestao.criadoEm;
    final descricao = sugestao.descricao?.trim() ?? '';
    final url = sugestao.fotoUrl;
    final secundario = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sugestao.temFoto && url != null)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                CloudinaryUrl.coverCard(url),
                fit: BoxFit.cover,
                semanticLabel: 'Foto de ${sugestao.nome}',
                loadingBuilder: (context, child, progresso) =>
                    progresso == null ? child : const ImagemCarregando(),
                errorBuilder: (_, _, _) => const ImagemIndisponivel(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sugestao.nome,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${sugestao.tipo.label} · '
                  '${sugestao.cidade}-${sugestao.estado}',
                  style: secundario,
                ),
                if (autor != null)
                  Text(
                    'Sugerido por ${autor.nome}'
                    '${autor.username.isEmpty ? '' : ' (@${autor.username})'}',
                    style: secundario,
                  ),
                if (criadoEm != null)
                  Text('Enviada ${_quando(criadoEm)}', style: secundario),
                if (descricao.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(descricao, style: textTheme.bodyLarge),
                ],
                const SizedBox(height: AppSpacing.sm),
                MapaPino(
                  latitude: sugestao.latitude,
                  longitude: sugestao.longitude,
                ),
                const SizedBox(height: AppSpacing.md),
                if (moderando)
                  const Center(
                    child: SizedBox(
                      height: 48,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onRejeitar,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.block),
                        label: const Text('Rejeitar'),
                      ),
                      FilledButton.icon(
                        onPressed: onAprovar,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.check),
                        label: const Text('Aprovar'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _quando(DateTime data) {
    final texto = TempoRelativo.formatar(data.toLocal());
    return texto.contains('/') ? 'em $texto' : texto;
  }
}
