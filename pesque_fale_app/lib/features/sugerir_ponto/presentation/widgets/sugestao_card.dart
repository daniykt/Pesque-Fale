import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../core/utils/tempo_relativo.dart';
import '../../../../shared/utils/tipo_visuals.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../domain/status_sugestao.dart';
import '../../domain/sugestao_ponto.dart';

class SugestaoCard extends StatelessWidget {
  const SugestaoCard({super.key, required this.sugestao, this.onVerPonto});

  final SugestaoPonto sugestao;
  final VoidCallback? onVerPonto;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final criadoEm = sugestao.criadoEm;
    final motivo = sugestao.motivoRejeicao?.trim();

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.mdRadius),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Miniatura(sugestao: sugestao),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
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
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      if (criadoEm != null)
                        Text(
                          'Enviada ${_quando(criadoEm)}',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      SeloStatusSugestao(status: sugestao.status),
                    ],
                  ),
                ),
              ],
            ),
            if (sugestao.status == StatusSugestao.rejeitada) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                motivo == null || motivo.isEmpty
                    ? 'A equipe não informou o motivo.'
                    : 'Motivo: $motivo',
                style: textTheme.bodyMedium,
              ),
            ],
            if (sugestao.status == StatusSugestao.pendente) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'A equipe ainda vai analisar este local.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
            if (onVerPonto != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onVerPonto,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.place_outlined),
                  label: const Text('Ver o ponto'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _quando(DateTime data) {
    final texto = TempoRelativo.formatar(data.toLocal());
    return texto.contains('/') ? 'em $texto' : texto;
  }
}

class SeloStatusSugestao extends StatelessWidget {
  const SeloStatusSugestao({super.key, required this.status});

  final StatusSugestao status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final (fundo, texto, icone) = switch (status) {
      StatusSugestao.pendente => (
        colors.warning,
        colors.onWarning,
        Icons.hourglass_empty,
      ),
      StatusSugestao.aprovada => (
        colors.success,
        colors.onSuccess,
        Icons.check_circle_outline,
      ),
      StatusSugestao.rejeitada => (
        colors.danger,
        colors.onDanger,
        Icons.cancel_outlined,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: AppRadius.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 18, color: texto),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(
            child: Text(
              status.label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: texto,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({required this.sugestao});

  final SugestaoPonto sugestao;

  static const _lado = 72.0;

  @override
  Widget build(BuildContext context) {
    final url = sugestao.fotoUrl;
    final Widget conteudo;
    if (sugestao.temFoto && url != null) {
      conteudo = Image.network(
        CloudinaryUrl.otimizar(url, largura: 160, altura: 160),
        fit: BoxFit.cover,
        semanticLabel: 'Foto de ${sugestao.nome}',
        loadingBuilder: (context, child, progresso) => progresso == null
            ? child
            : const ImagemCarregando(tamanhoIcone: 24),
        errorBuilder: (_, _, _) =>
            const ImagemIndisponivel(tamanhoIcone: 24, mostrarTexto: false),
      );
    } else {
      final cor = TipoVisuals.corDe(sugestao.tipo);
      conteudo = ColoredBox(
        color: cor.withValues(alpha: 0.15),
        child: Icon(TipoVisuals.iconeDe(sugestao.tipo), color: cor, size: 32),
      );
    }

    return ClipRRect(
      borderRadius: AppRadius.smRadius,
      child: SizedBox(width: _lado, height: _lado, child: conteudo),
    );
  }
}
