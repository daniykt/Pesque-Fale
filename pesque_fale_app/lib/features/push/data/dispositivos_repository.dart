abstract class DispositivosRepository {
  Future<void> registrar(String token);

  Future<void> remover(String token);
}
