import '../../../core/data/paged_result.dart';
import '../../feed/domain/publicacao.dart';
import '../domain/arquivo_video.dart';
import '../domain/assinatura_video.dart';
import 'envio_video_cloudinary_client.dart';
import 'videos_api_client.dart';
import 'videos_exceptions.dart';
import 'videos_repository.dart';

class VideosRepositoryHttp implements VideosRepository {
  VideosRepositoryHttp({required this.apiClient, required this.envioClient});

  final VideosApiClient apiClient;
  final EnvioVideoCloudinaryClient envioClient;

  @override
  Future<AssinaturaVideo> assinar({required int tamanho}) async {
    final json = await apiClient.assinar(tamanho: tamanho);
    final data = json['data'];
    try {
      if (data is! Map<String, dynamic>) throw const FormatException();
      return AssinaturaVideo.fromJson(data);
    } on FormatException {
      throw const VideosException('Erro no servidor. Tente novamente.');
    }
  }

  @override
  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  }) {
    return envioClient.enviar(
      arquivo,
      assinatura,
      aoProgredir: aoProgredir,
      cancelamento: cancelamento,
    );
  }

  @override
  Future<Publicacao> publicar({
    required String videoUrl,
    String? descricao,
    String? localTexto,
    double? avaliacaoNota,
    String? pontoId,
    List<String> tags = const [],
  }) async {
    final json = await apiClient.publicar({
      'videoUrl': videoUrl,
      'descricao': ?descricao,
      'localTexto': ?localTexto,
      'avaliacaoNota': ?avaliacaoNota,
      'pontoId': ?pontoId,
      'tags': tags,
    });
    final data = (json['data'] as Map<String, dynamic>?) ?? json;
    return Publicacao.fromJson(data);
  }

  @override
  Future<PagedResult<Publicacao>> listar({
    int pagina = 1,
    int porPagina = 10,
  }) async {
    final json = await apiClient.listar(pagina: pagina, porPagina: porPagina);
    final data = (json['data'] as List<dynamic>?) ?? const [];
    final meta = json['meta'] as Map<String, dynamic>? ?? const {};
    return PagedResult(
      items: data
          .map((e) => Publicacao.fromJson(e as Map<String, dynamic>))
          .where((p) => p.ehVideo)
          .toList(),
      total: meta['total'] as int? ?? 0,
      pagina: meta['pagina'] as int? ?? pagina,
      porPagina: meta['porPagina'] as int? ?? porPagina,
    );
  }
}
