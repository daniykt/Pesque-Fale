import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../domain/reprodutor_video.dart';

class ReprodutorVideoPlayer implements ReprodutorVideo {
  ReprodutorVideoPlayer(String url)
    : _controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );

  final VideoPlayerController _controller;
  final ValueNotifier<SituacaoReprodutor> _situacao = ValueNotifier(
    SituacaoReprodutor.carregando,
  );
  bool _descartado = false;

  @override
  ValueListenable<SituacaoReprodutor> get situacao => _situacao;

  @override
  double get proporcao {
    final valor = _controller.value;
    return valor.isInitialized && valor.aspectRatio > 0
        ? valor.aspectRatio
        : 9 / 16;
  }

  @override
  Future<void> iniciar() async {
    _controller.addListener(_aoMudar);
    try {
      await _controller.initialize();
    } catch (_) {
      if (!_descartado) _situacao.value = SituacaoReprodutor.erro;
      return;
    }
    _aoMudar();
  }

  void _aoMudar() {
    if (_descartado) return;
    final valor = _controller.value;
    _situacao.value = switch (valor) {
      VideoPlayerValue(hasError: true) => SituacaoReprodutor.erro,
      VideoPlayerValue(isInitialized: false) => SituacaoReprodutor.carregando,
      VideoPlayerValue(isCompleted: true) => SituacaoReprodutor.terminou,
      VideoPlayerValue(isPlaying: true) => SituacaoReprodutor.tocando,
      _ => SituacaoReprodutor.pronto,
    };
  }

  @override
  Future<void> tocar() async {
    if (_descartado || !_controller.value.isInitialized) return;
    await _controller.play();
  }

  @override
  Future<void> pausar() async {
    if (_descartado || !_controller.value.isInitialized) return;
    await _controller.pause();
  }

  @override
  Future<void> recomecar() async {
    if (_descartado || !_controller.value.isInitialized) return;
    await _controller.seekTo(Duration.zero);
    await _controller.play();
  }

  @override
  Future<void> definirVolume(double volume) async {
    if (_descartado) return;
    await _controller.setVolume(volume);
  }

  @override
  Widget construirImagem() => VideoPlayer(_controller);

  @override
  void descartar() {
    if (_descartado) return;
    _descartado = true;
    _controller.removeListener(_aoMudar);
    _controller.dispose();
  }
}
