import '../../../core/data/paged_result.dart';
import '../../pesquisa/domain/ponto.dart';
import '../domain/nova_sugestao_ponto.dart';
import '../domain/status_sugestao.dart';
import '../domain/sugestao_ponto.dart';

abstract class SugestoesPontoRepository {
  Future<SugestaoPonto> criar(NovaSugestaoPonto nova);

  Future<PagedResult<SugestaoPonto>> listarMinhas({
    int pagina = 1,
    int porPagina = 20,
  });

  Future<PagedResult<SugestaoPonto>> listarParaModeracao({
    StatusSugestao status = StatusSugestao.pendente,
    int pagina = 1,
    int porPagina = 20,
  });

  Future<Ponto> aprovar(String id);

  Future<SugestaoPonto> rejeitar(String id, {String? motivo});
}
