import 'compartilhar_repository.dart';

class CompartilharRepositoryMock implements CompartilharRepository {
  static const _delay = Duration(milliseconds: 400);

  @override
  Future<void> enviarPublicacao({
    required String outroId,
    required String publicacaoId,
  }) async {
    await Future.delayed(_delay);
  }
}
