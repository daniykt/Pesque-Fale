import '../../../core/data/paged_result.dart';
import '../../pesquisa/domain/ponto.dart';
import '../domain/nova_sugestao_ponto.dart';
import '../domain/status_sugestao.dart';
import '../domain/sugestao_ponto.dart';
import 'sugestoes_ponto_api_client.dart';
import 'sugestoes_ponto_repository.dart';

class SugestoesPontoRepositoryHttp implements SugestoesPontoRepository {
  SugestoesPontoRepositoryHttp({required this.apiClient});

  final SugestoesPontoApiClient apiClient;

  @override
  Future<SugestaoPonto> criar(NovaSugestaoPonto nova) async {
    final json = await apiClient.criar(nova.toJson());
    return SugestaoPonto.fromJson(json);
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarMinhas({
    int pagina = 1,
    int porPagina = 20,
  }) async {
    final json = await apiClient.listarMinhas(
      pagina: pagina,
      porPagina: porPagina,
    );
    return _pagina(json, pagina, porPagina);
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarParaModeracao({
    StatusSugestao status = StatusSugestao.pendente,
    int pagina = 1,
    int porPagina = 20,
  }) async {
    final json = await apiClient.listarParaModeracao(
      status: status.apiValue,
      pagina: pagina,
      porPagina: porPagina,
    );
    return _pagina(json, pagina, porPagina);
  }

  @override
  Future<Ponto> aprovar(String id) async {
    final json = await apiClient.aprovar(id);
    return Ponto.fromJson(json);
  }

  @override
  Future<SugestaoPonto> rejeitar(String id, {String? motivo}) async {
    final json = await apiClient.rejeitar(id, motivo: motivo);
    return SugestaoPonto.fromJson(json);
  }

  PagedResult<SugestaoPonto> _pagina(
    Map<String, dynamic> json,
    int pagina,
    int porPagina,
  ) {
    final data = (json['data'] as List<dynamic>?) ?? const [];
    final meta = json['meta'] as Map<String, dynamic>? ?? const {};
    return PagedResult(
      items: data
          .map((e) => SugestaoPonto.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: meta['total'] as int? ?? 0,
      pagina: meta['pagina'] as int? ?? pagina,
      porPagina: meta['porPagina'] as int? ?? porPagina,
    );
  }
}
