import 'dispositivos_api_client.dart';
import 'dispositivos_repository.dart';

class DispositivosRepositoryHttp implements DispositivosRepository {
  DispositivosRepositoryHttp({required this.apiClient});

  static const plataforma = 'android';

  final DispositivosApiClient apiClient;

  @override
  Future<void> registrar(String token) =>
      apiClient.registrar(token: token, plataforma: plataforma);

  @override
  Future<void> remover(String token) => apiClient.remover(token);
}
