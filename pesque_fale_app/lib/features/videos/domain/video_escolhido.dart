import 'arquivo_video.dart';

class VideoEscolhido {
  const VideoEscolhido({required this.arquivo, required this.duracao});

  static const duracaoMaxima = 30;
  static const tamanhoMaximo = 100 * 1024 * 1024;
  static const _toleranciaDuracao = 30.5;

  final ArquivoVideo arquivo;
  final double? duracao;

  String? get problema {
    if (arquivo.tamanho <= 0) {
      return 'Não foi possível ler este vídeo. Escolha outro vídeo.';
    }
    if (arquivo.tamanho > tamanhoMaximo) {
      return 'O vídeo deve ter no máximo 100 MB.';
    }
    final segundos = duracao;
    if (segundos == null || segundos <= 0) {
      return 'Não foi possível ler este vídeo. Escolha outro vídeo.';
    }
    if ((segundos * 10).round() / 10 > _toleranciaDuracao) {
      return 'O vídeo deve ter no máximo $duracaoMaxima segundos.';
    }
    return null;
  }

  String get resumo {
    final total = (duracao ?? 0).round();
    final tempo = '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
    final mb = arquivo.tamanho / (1024 * 1024);
    final tamanho = mb < 10
        ? mb.toStringAsFixed(1).replaceAll('.', ',')
        : mb.round().toString();
    return '$tempo · $tamanho MB';
  }
}
