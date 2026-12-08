import 'compartilhar_repository.dart';
import 'conversas_api_client.dart';

class CompartilharRepositoryHttp implements CompartilharRepository {
  CompartilharRepositoryHttp({required this.apiClient});

  final ConversasApiClient apiClient;

  @override
  Future<void> enviarPublicacao({
    required String outroId,
    required String publicacaoId,
  }) async {
    await apiClient.compartilhar(outroId: outroId, publicacaoId: publicacaoId);
  }
}
