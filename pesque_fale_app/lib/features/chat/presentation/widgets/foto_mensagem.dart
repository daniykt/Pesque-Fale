import 'package:flutter/material.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/utils/cloudinary_url.dart';
import '../../../../shared/widgets/foto_tela_cheia.dart';
import '../../../../shared/widgets/imagem_placeholder.dart';
import '../../domain/mensagem.dart';

class FotoMensagem extends StatelessWidget {
  const FotoMensagem({super.key, required this.mensagemId, this.imagem});

  final String mensagemId;
  final ImagemMensagem? imagem;

  static const ladoNaBolha = 720;
  static const ladoTelaCheia = 1600;
  static const proporcaoPadrao = 4 / 3;

  @override
  Widget build(BuildContext context) {
    final imagem = this.imagem;
    final proporcao = (imagem?.proporcao ?? proporcaoPadrao).clamp(0.5, 2.0);

    return SizedBox(
      width: double.infinity,
      child: ClipRRect(
        borderRadius: AppRadius.mdRadius,
        child: AspectRatio(
          aspectRatio: proporcao,
          child: imagem == null
              ? const ImagemIndisponivel(tamanhoIcone: 32)
              : _Foto(mensagemId: mensagemId, url: imagem.url),
        ),
      ),
    );
  }
}

class _Foto extends StatelessWidget {
  const _Foto({required this.mensagemId, required this.url});

  final String mensagemId;
  final String url;

  @override
  Widget build(BuildContext context) {
    void ampliar() => FotoTelaCheia.abrir(
      context,
      url: CloudinaryUrl.limitar(url, lado: FotoMensagem.ladoTelaCheia),
      heroTag: 'foto-mensagem-$mensagemId',
    );

    return Semantics(
      button: true,
      label: 'Foto. Toque para ampliar',
      onTap: ampliar,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: ampliar,
        child: Hero(
          tag: 'foto-mensagem-$mensagemId',
          child: Image.network(
            CloudinaryUrl.limitar(url, lado: FotoMensagem.ladoNaBolha),
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progresso) => progresso == null
                ? child
                : const ImagemCarregando(tamanhoIcone: 32),
            errorBuilder: (_, _, _) =>
                const ImagemIndisponivel(tamanhoIcone: 32),
          ),
        ),
      ),
    );
  }
}
