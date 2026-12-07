import '../domain/resultado_sessao.dart';

abstract class SessaoRepository {
  Future<ResultadoSessao> restaurar();
}
