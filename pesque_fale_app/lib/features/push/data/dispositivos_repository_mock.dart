import 'dispositivos_repository.dart';

class DispositivosRepositoryMock implements DispositivosRepository {
  final Set<String> tokens = {};

  @override
  Future<void> registrar(String token) async => tokens.add(token);

  @override
  Future<void> remover(String token) async => tokens.remove(token);
}
