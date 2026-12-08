import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../chat/presentation/widgets/enviar_no_chat_sheet.dart';
import '../../domain/publicacao.dart';

enum _Opcao { chat, foraDoApp }

class CompartilharSheet {
  CompartilharSheet._();

  static Future<void> show(BuildContext context, Publicacao publicacao) async {
    final opcao = await showModalBottomSheet<_Opcao>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).extension<AppColors>()!;
        final textos = Theme.of(sheetContext).textTheme;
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
                  'Compartilhar',
                  style: textos.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              ListTile(
                leading: Icon(Icons.send_outlined, color: colors.primaryAccent),
                title: const Text('Enviar no chat'),
                subtitle: const Text('Para alguém com quem você conversa'),
                onTap: () => Navigator.pop(sheetContext, _Opcao.chat),
              ),
              ListTile(
                leading: Icon(Icons.share, color: colors.primaryAccent),
                title: const Text('Compartilhar fora do app'),
                subtitle: const Text('WhatsApp, e-mail e outros apps'),
                onTap: () => Navigator.pop(sheetContext, _Opcao.foraDoApp),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );

    switch (opcao) {
      case _Opcao.foraDoApp:
        Share.share(textoCompartilhamento(publicacao));
      case _Opcao.chat:
        if (!context.mounted) return;
        if (context.read<AuthProvider>().usuario == null) {
          AppSnackbar.showInfo(context, 'Faça login para interagir');
          return;
        }
        await EnviarNoChatSheet.show(context, publicacaoId: publicacao.id);
      case null:
        return;
    }
  }

  static String textoCompartilhamento(Publicacao p) =>
      'Confira a publicação de ${p.autorNome} no Pesque & Fale'
      '${p.descricao != null && p.descricao!.isNotEmpty ? ": ${p.descricao}" : ""}';
}
