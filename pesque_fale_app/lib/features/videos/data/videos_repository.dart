import '../../../core/data/paged_result.dart';
import '../../feed/domain/publicacao.dart';
import '../domain/arquivo_video.dart';
import '../domain/assinatura_video.dart';

abstract class VideosRepository {
  Future<AssinaturaVideo> assinar({required int tamanho});

  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  });

  Future<Publicacao> publicar({
    required String videoUrl,
    String? descricao,
    String? localTexto,
    double? avaliacaoNota,
    String? pontoId,
    List<String> tags = const [],
  });

  Future<PagedResult<Publicacao>> listar({int pagina = 1, int porPagina = 10});
}
