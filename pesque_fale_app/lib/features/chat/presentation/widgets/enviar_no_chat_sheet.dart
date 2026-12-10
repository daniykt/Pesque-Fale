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
import '../../data/mutuos_repository.dart';
import '../../providers/compartilhar_no_chat_provider.dart';
import '../../providers/inbox_provider.dart';
import '../../providers/mutuos_sem_conversa_provider.dart';

typedef ResultadoEnvio = ({bool enviou, String mensagem});

enum _EstadoSecao { carregando, erro, vazia, comItens }

class EnviarNoChatSheet extends StatelessWidget {
  const EnviarNoChatSheet({super.key, required this.publicacaoId});

  final String publicacaoId;

  static const double _thresholdCarregarMais = 300;

  static Future<void> show(
    BuildContext context, {
    required String publicacaoId,
  }) async {
    final inbox = context.read<InboxProvider>();
    final repository = context.read<CompartilharRepository>();
    final mutuosRepository = context.read<MutuosRepository>();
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
          ChangeNotifierProvider<MutuosSemConversaProvider>(
            create: (_) =>
                MutuosSemConversaProvider(repository: mutuosRepository)
                  ..carregarInicial(),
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

  Future<void> _escolher(
    BuildContext context, {
    required String outroId,
    required String nome,
  }) async {
    final envio = context.read<CompartilharNoChatProvider>();
    final navigator = Navigator.of(context);
    final confirmou = await ConfirmacaoSheet.show(
      context,
      titulo: 'Enviar para $nome?',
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
        outroId: outroId,
        publicacaoId: publicacaoId,
      );
      if (!enviou) return;
      resultado = (enviou: true, mensagem: 'Enviada para $nome');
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

  bool _aoRolar(ScrollNotification notificacao, MutuosSemConversaProvider m) {
    final metricas = notificacao.metrics;
    if (m.hasMore &&
        !m.falhouCarregarMais &&
        metricas.pixels >= metricas.maxScrollExtent - _thresholdCarregarMais) {
      m.carregarMais();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;
    final inbox = context.watch<InboxProvider>();
    final envio = context.watch<CompartilharNoChatProvider>();
    final mutuosProvider = context.watch<MutuosSemConversaProvider>();

    final conversas = inbox.conversasInternas
        .where((c) => c.temMensagem)
        .toList();
    final idsComConversa = conversas.map((c) => c.outroId).toSet();
    final mutuos = mutuosProvider.itens
        .where((m) => !idsComConversa.contains(m.id))
        .toList();

    final estadoConversas = conversas.isNotEmpty
        ? _EstadoSecao.comItens
        : switch (inbox.status) {
            StatusInbox.carregando => _EstadoSecao.carregando,
            StatusInbox.erro => _EstadoSecao.erro,
            StatusInbox.carregado => _EstadoSecao.vazia,
          };
    final estadoMutuos = switch (mutuosProvider.status) {
      StatusMutuos.carregando => _EstadoSecao.carregando,
      StatusMutuos.erro => _EstadoSecao.erro,
      StatusMutuos.carregado =>
        mutuos.isNotEmpty ? _EstadoSecao.comItens : _EstadoSecao.vazia,
    };

    VoidCallback? aoTocar(String outroId, String nome) => envio.enviando
        ? null
        : () => _escolher(context, outroId: outroId, nome: nome);

    final Widget conteudo;
    if (estadoConversas == _EstadoSecao.carregando &&
        estadoMutuos == _EstadoSecao.carregando) {
      conteudo = const _Carregando();
    } else if (estadoConversas == _EstadoSecao.vazia &&
        estadoMutuos == _EstadoSecao.vazia) {
      conteudo = const _Aviso(
        icone: Icons.chat_bubble_outline,
        titulo: 'Nenhuma conversa ainda',
        texto:
            'Você pode enviar para quem você segue e também segue você. '
            'Para conversar, vocês dois precisam se seguir.',
      );
    } else {
      final mostrarCabecalhos =
          estadoConversas != _EstadoSecao.vazia &&
          estadoMutuos != _EstadoSecao.vazia;
      final itens = <Widget>[
        if (mostrarCabecalhos) const _Cabecalho('Conversas'),
        ...switch (estadoConversas) {
          _EstadoSecao.carregando => [const _Carregando()],
          _EstadoSecao.erro => [
            _Aviso(
              icone: Icons.wifi_off,
              titulo: 'Não foi possível carregar suas conversas.',
              acao: _BotaoTentarDeNovo(onPressed: inbox.carregar),
            ),
          ],
          _EstadoSecao.vazia => const <Widget>[],
          _EstadoSecao.comItens => [
            for (final conversa in conversas)
              _ItemDestino(
                key: ValueKey('conversa-${conversa.id}'),
                nome: conversa.outroNome,
                username: conversa.outroUsername,
                foto: conversa.outroFoto,
                enviando: envio.enviandoPara == conversa.outroId,
                onTap: aoTocar(conversa.outroId, conversa.outroNome),
              ),
          ],
        },
        if (mostrarCabecalhos) const _Cabecalho('Seguidores mútuos'),
        ...switch (estadoMutuos) {
          _EstadoSecao.carregando => [const _Carregando()],
          _EstadoSecao.erro => [
            _Aviso(
              icone: Icons.wifi_off,
              titulo: 'Não foi possível carregar seus seguidores mútuos.',
              acao: _BotaoTentarDeNovo(
                onPressed: mutuosProvider.carregarInicial,
              ),
            ),
          ],
          _EstadoSecao.vazia => const <Widget>[],
          _EstadoSecao.comItens => [
            for (final mutuo in mutuos)
              _ItemDestino(
                key: ValueKey('mutuo-${mutuo.id}'),
                nome: mutuo.nome,
                username: mutuo.username,
                foto: mutuo.fotoPerfil,
                enviando: envio.enviandoPara == mutuo.id,
                onTap: aoTocar(mutuo.id, mutuo.nome),
              ),
            if (mutuosProvider.carregandoMais) const _Carregando(),
            if (mutuosProvider.falhouCarregarMais)
              Center(
                child: _BotaoTentarDeNovo(
                  onPressed: mutuosProvider.carregarMais,
                ),
              ),
          ],
        },
      ];
      conteudo = NotificationListener<ScrollNotification>(
        onNotification: (n) => _aoRolar(n, mutuosProvider),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: itens.length,
          itemBuilder: (_, i) => itens[i],
        ),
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

class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textos = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          texto,
          style: textos.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: CircularProgressIndicator(color: colors.primaryAccent),
      ),
    );
  }
}

class _BotaoTentarDeNovo extends StatelessWidget {
  const _BotaoTentarDeNovo({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return TextButton(
      onPressed: onPressed,
      child: Text(
        'Tentar de novo',
        style: TextStyle(color: colors.primaryAccent),
      ),
    );
  }
}

class _ItemDestino extends StatelessWidget {
  const _ItemDestino({
    super.key,
    required this.nome,
    required this.username,
    required this.foto,
    required this.enviando,
    required this.onTap,
  });

  final String nome;
  final String? username;
  final String? foto;
  final bool enviando;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final foto = CloudinaryUrl.avatar(this.foto, tamanho: 96);
    final username = this.username;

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
        nome,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.textPrimary),
      ),
      subtitle: username == null
          ? null
          : Text(
              '@$username',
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
