abstract class ConversasException implements Exception {
  const ConversasException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NaoAutenticadoException extends ConversasException {
  const NaoAutenticadoException()
    : super('Faça login para ver suas conversas.');
}

class NetworkException extends ConversasException {
  const NetworkException() : super('Sem conexão com o servidor.');
}

class InternalServerException extends ConversasException {
  const InternalServerException()
    : super('Erro no servidor. Tente novamente.');
}

class SemMutualFollowException extends ConversasException {
  const SemMutualFollowException()
    : super('Vocês precisam se seguir para conversar.');
}

class PublicacaoNaoEncontradaException extends ConversasException {
  const PublicacaoNaoEncontradaException()
    : super('Esta publicação não está mais disponível.');
}

class FotoGrandeDemaisException extends ConversasException {
  const FotoGrandeDemaisException() : super('A foto deve ter no máximo 5 MB.');
}

class FormatoFotoNaoSuportadoException extends ConversasException {
  const FormatoFotoNaoSuportadoException()
    : super('Formato não suportado. Use JPG, PNG ou WebP.');
}
