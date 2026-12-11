abstract class SugestoesPontoException implements Exception {
  const SugestoesPontoException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SugestoesSemConexaoException extends SugestoesPontoException {
  const SugestoesSemConexaoException() : super('Sem conexão com o servidor.');
}

class SugestoesErroServidorException extends SugestoesPontoException {
  const SugestoesErroServidorException()
    : super('Erro no servidor. Tente novamente.');
}

class SugestoesNaoAutenticadoException extends SugestoesPontoException {
  const SugestoesNaoAutenticadoException()
    : super('Faça login para sugerir um ponto.');
}

class SugestoesSemPermissaoException extends SugestoesPontoException {
  const SugestoesSemPermissaoException()
    : super('Só administradores podem fazer isso.');
}

class LimiteSugestoesException extends SugestoesPontoException {
  const LimiteSugestoesException()
    : super(
        'Você já tem 5 sugestões em análise. Aguarde a resposta antes de enviar outra.',
      );
}

class SugestaoJaModeradaException extends SugestoesPontoException {
  const SugestaoJaModeradaException()
    : super('Esta sugestão já foi analisada.');
}

class SugestaoNaoEncontradaException extends SugestoesPontoException {
  const SugestaoNaoEncontradaException() : super('Sugestão não encontrada.');
}

class SugestaoValidationException extends SugestoesPontoException {
  const SugestaoValidationException(super.message);
}
