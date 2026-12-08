import 'package:flutter/material.dart';

import '../../../../core/router/rota_detalhe_publicacao.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../domain/mensagem.dart';

class CardPublicacaoCompartilhada extends StatelessWidget {
  const CardPublicacaoCompartilhada({super.key, required this.publicacao});

  final PublicacaoCompartilhada? publicacao;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final publicacao = this.publicacao;

    return SizedBox(
      width: double.infinity,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdRadius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: publicacao == null
            ? const _Indisponivel()
            : _Disponivel(publicacao: publicacao),
      ),
    );
  }
}

class _Disponivel extends StatelessWidget {
  const _Disponivel({required this.publicacao});

  final PublicacaoCompartilhada publicacao;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final imagemUrl = publicacao.imagemUrl;
    final descricao = publicacao.descricao?.trim() ?? '';

    void abrir() => Navigator.of(
      context,
    ).pushNamed(rotaDetalhePublicacaoNome, arguments: publicacao.id);

    return Semantics(
      button: true,
      label: 'Publicação de ${publicacao.autorNome}. Ver publicação',
      onTap: abrir,
      excludeSemantics: true,
      child: InkWell(
        onTap: abrir,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (imagemUrl != null && imagemUrl.trim().isNotEmpty)
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.network(
                  CloudinaryUrl.otimizar(imagemUrl, largura: 640, altura: 480),
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progresso) =>
                      progresso == null
                      ? child
                      : const ImagemCarregando(tamanhoIcone: 32),
                  errorBuilder: (_, _, _) => const ImagemIndisponivel(
                    tamanhoIcone: 32,
                    mostrarTexto: false,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    publicacao.autorNome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (descricao.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      descricao,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Ver publicação',
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.primaryAccent,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: colors.primaryAccent,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Indisponivel extends StatelessWidget {
  const _Indisponivel();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.hide_image_outlined, color: colors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Publicação indisponível',
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
