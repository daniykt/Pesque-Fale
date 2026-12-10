import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/confirmacao_sheet.dart';
import '../../data/compartilhar_repository.dart';
import '../../data/conversas_exceptions.dart';
import '../../domain/conversa.dart';
import '../../providers/compartilhar_no_chat_provider.dart';
import '../../providers/inbox_provider.dart';

typedef ResultadoEnvio = ({bool enviou, String mensagem});

class EnviarNoChatSheet extends StatelessWidget {
  const EnviarNoChatSheet({super.key, required this.publicacaoId});

  final String publicacaoId;

  static Future<void> show(
    BuildContext context, {
    required String publicacaoId,
  }) async {
    final inbox = context.read<InboxProvider>();
    final repository = context.read<CompartilharRepository>();
    if (inbox.status == StatusInbox.erro) inbox.carregar();

    final resultado = await showModalBottomSheet<ResultadoEnvio>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider<InboxProvider>.value(value: inbox),
          ChangeNotifierProvider<CompartilharNoChatProvider>(
            create: (_) => CompartilharNoChatProvider(repository: repository),
          ),
        ],
        child: EnviarNoChatSheet(publicacaoId: publicacaoId),
      ),
    );

    if (resultado == null || !context.mounted) return;
    if (resultado.enviou) {
      AppSnackbar.showSuccess(context, resultado.mensagem);
    } else {
      AppSnackbar.showError(context, resultado.mensagem);
    }
  }

  Future<void> _escolher(BuildContext context, Conversa conversa) async {
    final envio = context.read<CompartilharNoChatProvider>();
    final navigator = Navigator.of(context);
    final confirmou = await ConfirmacaoSheet.show(
      context,
      titulo: 'Enviar para ${conversa.outroNome}?',
      mensagem: 'A publicação vai aparecer na conversa de vocês.',
      confirmar: 'Enviar',
      iconeConfirmar: Icons.send,
      cancelar: 'Cancelar',
      destrutiva: false,
    );
    if (!confirmou) return;

    ResultadoEnvio resultado;
    try {
      final enviou = await envio.enviar(
        outroId: conversa.outroId,
        publicacaoId: publicacaoId,
      );
      if (!enviou) return;
      resultado = (
        enviou: true,
        mensagem: 'Enviada para ${conversa.outroNome}',
      );
    } on ConversasException catch (e) {
      resultado = (enviou: false, mensagem: e.message);
    } catch (_) {
      resultado = (
        enviou: false,
        mensagem: 'Não foi possível enviar. Tente novamente.',
      );
    }
    if (navigator.mounted) navigator.pop(resultado);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final inbox = context.watch<InboxProvider>();
    final envio = context.watch<CompartilharNoChatProvider>();
    final conversas = inbox.conversasInternas
        .where((c) => c.temMensagem)
        .toList();

    final Widget conteudo;
    if (conversas.isEmpty && inbox.status == StatusInbox.carregando) {
      conteudo = Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: CircularProgressIndicator(color: colors.primaryAccent),
        ),
      );
    } else if (conversas.isEmpty && inbox.status == StatusInbox.erro) {
      conteudo = _Aviso(
        icone: Icons.wifi_off,
        titulo: 'Não foi possível carregar suas conversas.',
        acao: TextButton(
          onPressed: inbox.carregar,
          child: Text(
            'Tentar de novo',
            style: TextStyle(color: colors.primaryAccent),
          ),
        ),
      );
    } else if (conversas.isEmpty) {
      conteudo = const _Aviso(
        icone: Icons.chat_bubble_outline,
        titulo: 'Nenhuma conversa ainda',
        texto:
            'Você pode enviar para quem já conversa com você. '
            'Para conversar, vocês dois precisam se seguir.',
      );
    } else {
      conteudo = ListView.builder(
        shrinkWrap: true,
        itemCount: conversas.length,
        itemBuilder: (context, i) {
          final conversa = conversas[i];
          return _ItemDestino(
            key: ValueKey(conversa.id),
            conversa: conversa,
            enviando: envio.enviandoPara == conversa.outroId,
            onTap: envio.enviando ? null : () => _escolher(context, conversa),
          );
        },
      );
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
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
                'Enviar no chat',
                style: textos.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Flexible(child: conteudo),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

class _ItemDestino extends StatelessWidget {
  const _ItemDestino({
    super.key,
    required this.conversa,
    required this.enviando,
    required this.onTap,
  });

  final Conversa conversa;
  final bool enviando;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final foto = CloudinaryUrl.avatar(conversa.outroFoto, tamanho: 96);

    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      minVerticalPadding: AppSpacing.sm,
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: colors.surfaceVariant,
        backgroundImage: foto != null ? NetworkImage(foto) : null,
        onBackgroundImageError: foto != null ? (_, _) {} : null,
        child: foto == null
            ? Icon(Icons.person, color: colors.textSecondary)
            : null,
      ),
      title: Text(
        conversa.outroNome,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.textPrimary),
      ),
      subtitle: Text(
        '@${conversa.outroUsername}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.textSecondary),
      ),
      trailing: enviando
          ? SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.primaryAccent,
              ),
            )
          : Icon(Icons.send_outlined, color: colors.primaryAccent),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icone,
    required this.titulo,
    this.texto,
    this.acao,
  });

  final IconData icone;
  final String titulo;
  final String? texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final texto = this.texto;
    final acao = this.acao;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 48, color: colors.textSecondary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: textos.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          if (texto != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: textos.bodyMedium?.copyWith(color: colors.textSecondary),
            ),
          ],
          if (acao != null) ...[const SizedBox(height: AppSpacing.sm), acao],
        ],
      ),
    );
  }
}
