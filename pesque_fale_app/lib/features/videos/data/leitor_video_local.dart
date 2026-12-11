import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../domain/arquivo_video.dart';
import '../domain/video_escolhido.dart';

class LeitorVideoLocal {
  const LeitorVideoLocal();

  static const _limiteLeitura = Duration(seconds: 15);

  Future<VideoEscolhido?> escolher() async {
    final arquivo = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (arquivo == null) return null;
    final tamanho = await arquivo.length();
    return VideoEscolhido(
      arquivo: ArquivoVideo(
        nome: arquivo.name,
        tamanho: tamanho,
        abrir: arquivo.openRead,
      ),
      duracao: tamanho > VideoEscolhido.tamanhoMaximo
          ? null
          : await _duracao(arquivo),
    );
  }

  Future<double?> _duracao(XFile arquivo) async {
    final controller = kIsWeb
        ? VideoPlayerController.networkUrl(Uri.parse(arquivo.path))
        : VideoPlayerController.file(File(arquivo.path));
    try {
      await controller.initialize().timeout(_limiteLeitura);
      final duracao = controller.value.duration;
      return duracao > Duration.zero ? duracao.inMilliseconds / 1000 : null;
    } catch (_) {
      return null;
    } finally {
      await controller.dispose();
    }
  }
}
