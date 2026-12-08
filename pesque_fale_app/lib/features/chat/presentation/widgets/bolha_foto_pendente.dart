import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../providers/envio_imagem_provider.dart';
import 'foto_mensagem.dart';

enum AcaoEnvioFalhou { tentarDeNovo, descartar }

class BolhaFotoPendente extends StatelessWidget {
  const BolhaFotoPendente({
    super.key,
    required this.pendente,
    required this.onTentarDeNovo,
    required this.onDescartar,
  });

  final EnvioImagemPendente pendente;
  final VoidCallback onTentarDeNovo;
  final VoidCallback onDescartar;

  Future<void> _escolherAcao(BuildContext context) async {
    final acao = await showModalBottomSheet<AcaoEnvioFalhou>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => _OpcoesEnvioFalhou(motivo: pendente.mensagemErro),
    );
    switch (acao) {
      case AcaoEnvioFalhou.tentarDeNovo:
        onTentarDeNovo();
      case AcaoEnvioFalhou.descartar:
        onDescartar();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final falhou = pendente.status == StatusEnvioImagem.erro;

    final foto = AspectRatio(
      aspectRatio: FotoMensagem.proporcaoPadrao,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            pendente.bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const ImagemIndisponivel(tamanhoIcone: 32),
          ),
          if (falhou) const _AvisoFalha() else const _Enviando(),
        ],
      ),
    );

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.all(AppSpacing.xxs),
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: AppRadius.lgRadius,
        ),
        child: SizedBox(
          width: double.infinity,
          child: ClipRRect(
            borderRadius: AppRadius.mdRadius,
            child: falhou
                ? Semantics(
                    button: true,
                    label: 'Foto não enviada. Toque para tentar de novo',
                    excludeSemantics: true,
                    onTap: () => _escolherAcao(context),
                    child: GestureDetector(
                      onTap: () => _escolherAcao(context),
                      child: foto,
                    ),
                  )
                : Semantics(
                    label: 'Enviando foto',
                    excludeSemantics: true,
                    child: foto,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Enviando extends StatelessWidget {
  const _Enviando();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return ColoredBox(
      color: colors.background.withValues(alpha: 0.35),
      child: Center(
        child: CircularProgressIndicator(color: colors.primaryAccent),
      ),
    );
  }
}

class _AvisoFalha extends StatelessWidget {
  const _AvisoFalha();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;

    return ColoredBox(
      color: colors.surface.withValues(alpha: 0.85),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: colors.danger, size: 32),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Não enviada. Toque para tentar de novo',
                textAlign: TextAlign.center,
                style: textos.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpcoesEnvioFalhou extends StatelessWidget {
  const _OpcoesEnvioFalhou({this.motivo});

  final String? motivo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final motivo = this.motivo;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Text(
              'A foto não foi enviada',
              style: textos.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (motivo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Text(
                motivo,
                style: textos.bodyLarge?.copyWith(color: colors.textSecondary),
              ),
            ),
          ListTile(
            leading: Icon(Icons.refresh, color: colors.primaryAccent),
            title: Text(
              'Tentar de novo',
              style: TextStyle(color: colors.textPrimary),
            ),
            onTap: () => Navigator.pop(context, AcaoEnvioFalhou.tentarDeNovo),
          ),
          ListTile(
            leading: Icon(Icons.delete_outline, color: colors.danger),
            title: Text('Descartar', style: TextStyle(color: colors.danger)),
            onTap: () => Navigator.pop(context, AcaoEnvioFalhou.descartar),
          ),
        ],
      ),
    );
  }
}
