class VideosException implements Exception {
  const VideosException(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

class SemConexaoVideosException extends VideosException {
  const SemConexaoVideosException() : super('Sem conexão com o servidor.');
}

class LimiteVideosException extends VideosException {
  const LimiteVideosException(super.mensagem);
}

class VideosIndisponiveisException extends VideosException {
  const VideosIndisponiveisException(super.mensagem);
}

class VideoRecusadoException extends VideosException {
  const VideoRecusadoException(super.mensagem);
}

class VideoJaPublicadoException extends VideosException {
  const VideoJaPublicadoException() : super('Este vídeo já foi publicado.');
}

class AssinaturaVideoExpiradaException extends VideosException {
  const AssinaturaVideoExpiradaException()
    : super('O envio demorou demais. Tente de novo.');
}

class EnvioVideoCanceladoException extends VideosException {
  const EnvioVideoCanceladoException() : super('Envio do vídeo cancelado.');
}
