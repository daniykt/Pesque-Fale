import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

class RejeitarSugestaoSheet {
  RejeitarSugestaoSheet._();

  static const limiteMotivo = 500;

  static Future<({String? motivo})?> show(
    BuildContext context, {
    required String nome,
  }) {
    return showModalBottomSheet<({String? motivo})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => _Conteudo(nome: nome),
    );
  }
}

class _Conteudo extends StatefulWidget {
  const _Conteudo({required this.nome});

  final String nome;

  @override
  State<_Conteudo> createState() => _ConteudoState();
}

class _ConteudoState extends State<_Conteudo> {
  final _motivo = TextEditingController();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  void _confirmar() {
    final texto = _motivo.text.trim();
    Navigator.of(context).pop((motivo: texto.isEmpty ? null : texto));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Não aprovar "${widget.nome}"?',
              style: textos.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'O local não vai aparecer no app. Quem sugeriu vê o motivo, '
              'se você escrever um.',
              style: textos.bodyLarge?.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const ValueKey('campo-motivo'),
              controller: _motivo,
              maxLength: RejeitarSugestaoSheet.limiteMotivo,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ex.: este local já existe no app.',
                border: OutlineInputBorder(borderRadius: AppRadius.mdRadius),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _confirmar,
                icon: const Icon(Icons.block),
                label: const Text('Não aprovar'),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Voltar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
