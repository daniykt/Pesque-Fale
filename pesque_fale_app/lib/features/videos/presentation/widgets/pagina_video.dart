import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/router/navegacao_perfil.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_video_cores.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../feed/domain/publicacao.dart';
import '../../../feed/presentation/widgets/comentarios_sheet.dart';
import '../../../feed/presentation/widgets/publicacao_menu_sheet.dart';
import '../../../feed/providers/feed_provider.dart';
import '../../domain/reprodutor_video.dart';
import '../../providers/reproducao_videos.dart';

class PaginaVideo extends StatelessWidget {
  const PaginaVideo({super.key, required this.publicacao});

  final Publicacao publicacao;

  @override
  Widget build(BuildContext context) {
    final reproducao = context.watch<ReproducaoVideos>();
    final p = publicacao;
    final reprodutor = reproducao.reprodutor(p.id);
    final topo = MediaQuery.paddingOf(context).top + kToolbarHeight;

    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          button: true,
          label: 'Vídeo de ${p.autorNome}',
          hint: reproducao.comSom
              ? 'Toque para desligar o som'
              : 'Toque para ligar o som',
          child: GestureDetector(
            key: const ValueKey('video-toque'),
            behavior: HitTestBehavior.opaque,
            onTap: reproducao.alternarSom,
            child: _Imagem(publicacao: p, reprodutor: reprodutor),
          ),
        ),
        if (reproducao.pedeAssistirDeNovo(p.id))
          Center(
            child: FilledButton.icon(
              onPressed: () => reproducao.assistirDeNovo(p.id),
              style: FilledButton.styleFrom(
                backgroundColor: AppVideoCores.veu,
                foregroundColor: AppVideoCores.conteudo,
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              ),
              icon: const Icon(Icons.replay),
              label: const Text('Assistir de novo'),
            ),
          ),
        Positioned(
          top: topo,
          right: AppSpacing.xs,
          child: IconButton(
            onPressed: reproducao.alternarSom,
            tooltip: reproducao.comSom ? 'Desligar o som' : 'Ligar o som',
            style: IconButton.styleFrom(
              backgroundColor: AppVideoCores.veu,
              foregroundColor: AppVideoCores.conteudo,
              minimumSize: const Size(48, 48),
            ),
            icon: Icon(reproducao.comSom ? Icons.volume_up : Icons.volume_off),
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: _Rodape(publicacao: p)),
      ],
    );
  }
}

class _Imagem extends StatelessWidget {
  const _Imagem({required this.publicacao, required this.reprodutor});

  final Publicacao publicacao;
  final ReprodutorVideo? reprodutor;

  @override
  Widget build(BuildContext context) {
    final r = reprodutor;
    if (r == null) return _Capa(publicacao: publicacao, carregando: true);

    return ValueListenableBuilder<SituacaoReprodutor>(
      valueListenable: r.situacao,
      builder: (context, situacao, _) => switch (situacao) {
        SituacaoReprodutor.carregando => _Capa(
          publicacao: publicacao,
          carregando: true,
        ),
        SituacaoReprodutor.erro => _Falha(publicacao: publicacao),
        _ => Center(
          child: AspectRatio(
            aspectRatio: r.proporcao,
            child: r.construirImagem(),
          ),
        ),
      },
    );
  }
}

class _Capa extends StatelessWidget {
  const _Capa({required this.publicacao, this.carregando = false});

  final Publicacao publicacao;
  final bool carregando;

  @override
  Widget build(BuildContext context) {
    final url = publicacao.imagemUrl;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url != null && url.isNotEmpty)
          Image.network(
            CloudinaryUrl.limitar(url, lado: 720),
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.shrink(),
          ),
        if (carregando)
          const Center(
            child: CircularProgressIndicator(color: AppVideoCores.conteudo),
          ),
      ],
    );
  }
}

class _Falha extends StatelessWidget {
  const _Falha({required this.publicacao});

  final Publicacao publicacao;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Capa(publicacao: publicacao),
        const ColoredBox(color: AppVideoCores.veu),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Não foi possível carregar o vídeo.',
                textAlign: TextAlign.center,
                style: textos.bodyLarge?.copyWith(
                  color: AppVideoCores.conteudo,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => context.read<ReproducaoVideos>().tentarDeNovo(
                  publicacao.id,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppVideoCores.conteudo,
                  side: const BorderSide(color: AppVideoCores.conteudo),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rodape extends StatefulWidget {
  const _Rodape({required this.publicacao});

  final Publicacao publicacao;

  @override
  State<_Rodape> createState() => _RodapeState();
}

class _RodapeState extends State<_Rodape> {
  bool _curtindo = false;

  Future<void> _curtir() async {
    if (context.read<AuthProvider>().usuario == null) {
      AppSnackbar.showInfo(context, 'Faça login para interagir');
      return;
    }
    setState(() => _curtindo = true);
    try {
      await context.read<FeedProvider>().curtirOuDescurtir(widget.publicacao);
    } catch (_) {
      if (mounted) AppSnackbar.showError(context, 'Não foi possível curtir');
    } finally {
      if (mounted) setState(() => _curtindo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final p = widget.publicacao;
    final foto = CloudinaryUrl.avatar(p.autorFoto, tamanho: 80);
    final descricao = p.descricao?.trim() ?? '';

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppVideoCores.transparente, AppVideoCores.veu],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: 'Abrir o perfil de ${p.autorNome}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => abrirPerfil(context, p.autorId),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: AppVideoCores.veuLeve,
                          foregroundImage: foto != null
                              ? NetworkImage(foto)
                              : null,
                          onForegroundImageError: foto != null
                              ? (_, _) {}
                              : null,
                          child: const Icon(
                            Icons.person,
                            color: AppVideoCores.conteudo,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            p.autorNome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textos.titleMedium?.copyWith(
                              color: AppVideoCores.conteudo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (descricao.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    descricao,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodyLarge?.copyWith(
                      color: AppVideoCores.conteudo,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  _BotaoAcao(
                    icone: p.jaCurtiu ? Icons.favorite : Icons.favorite_border,
                    corIcone: p.jaCurtiu
                        ? AppVideoCores.curtido
                        : AppVideoCores.conteudo,
                    texto: '${p.curtidasCount}',
                    rotulo:
                        '${p.jaCurtiu ? 'Descurtir' : 'Curtir'}, '
                        '${p.curtidasCount} curtida'
                        '${p.curtidasCount != 1 ? 's' : ''}',
                    onTap: _curtindo ? null : _curtir,
                  ),
                  _BotaoAcao(
                    icone: Icons.chat_bubble_outline,
                    texto: '${p.comentariosCount}',
                    rotulo:
                        'Comentários, ${p.comentariosCount} '
                        'comentário${p.comentariosCount != 1 ? 's' : ''}',
                    onTap: () => ComentariosSheet.show(context, p),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => PublicacaoMenuSheet.show(context, p),
                    tooltip: 'Mais opções',
                    color: AppVideoCores.conteudo,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.more_horiz),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotaoAcao extends StatelessWidget {
  const _BotaoAcao({
    required this.icone,
    required this.texto,
    required this.rotulo,
    required this.onTap,
    this.corIcone = AppVideoCores.conteudo,
  });

  final IconData icone;
  final Color corIcone;
  final String texto;
  final String rotulo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: rotulo,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icone, color: corIcone, size: 26),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  texto,
                  style: textos.bodyLarge?.copyWith(
                    color: AppVideoCores.conteudo,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
