import '../domain/contato_mutuo.dart';
import 'conversas_api_client.dart';
import 'mutuos_repository.dart';

class MutuosRepositoryHttp implements MutuosRepository {
  MutuosRepositoryHttp({required this.apiClient});

  final ConversasApiClient apiClient;

  @override
  Future<PaginaMutuos> listarSemConversa({
    required int pagina,
    required int porPagina,
  }) async {
    final json = await apiClient.listarMutuosSemConversa(
      pagina: pagina,
      porPagina: porPagina,
    );
    final itens = ((json['data'] as List<dynamic>?) ?? const [])
        .map((e) => ContatoMutuo.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = json['meta'] as Map<String, dynamic>? ?? const {};
    return PaginaMutuos(
      itens: itens,
      total: meta['total'] as int? ?? itens.length,
    );
  }
}
