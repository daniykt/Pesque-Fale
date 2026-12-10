import '../domain/contato_mutuo.dart';

abstract class MutuosRepository {
  Future<PaginaMutuos> listarSemConversa({
    required int pagina,
    required int porPagina,
  });
}
