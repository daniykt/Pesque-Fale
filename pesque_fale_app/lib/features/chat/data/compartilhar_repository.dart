abstract class CompartilharRepository {
  Future<void> enviarPublicacao({
    required String outroId,
    required String publicacaoId,
  });
}
