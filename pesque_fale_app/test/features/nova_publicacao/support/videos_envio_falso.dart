import 'dart:async';

import 'package:pesque_fale_app/core/data/paged_result.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository.dart';
import 'package:pesque_fale_app/features/videos/domain/arquivo_video.dart';
import 'package:pesque_fale_app/features/videos/domain/assinatura_video.dart';
import 'package:pesque_fale_app/features/videos/domain/video_escolhido.dart';

const urlEnviada =
    'https://res.cloudinary.com/c/video/upload/v1/videos/ana/1.mp4';

VideoEscolhido videoEscolhido({
  double? duracao = 12,
  int tamanho = 8 * 1024 * 1024,
}) => VideoEscolhido(
  arquivo: ArquivoVideo(
    nome: 'pescaria.mp4',
    tamanho: tamanho,
    abrir: () => const Stream.empty(),
  ),
  duracao: duracao,
);

class VideosEnvioFalso implements VideosRepository {
  VideosEnvioFalso({DateTime? expiraEm})
    : expiraEm = expiraEm ?? DateTime(2026, 12, 11, 15);

  DateTime expiraEm;
  final assinaturas = <AssinaturaVideo>[];
  final envios = <AssinaturaVideo>[];
  final publicados = <Map<String, Object?>>[];

  final errosAssinar = <Object>[];
  final errosEnviar = <Object>[];
  final errosPublicar = <Object>[];
  Completer<void>? segurarEnvio;
  List<double> progressos = const [0.25, 0.5, 1];

  @override
  Future<AssinaturaVideo> assinar({required int tamanho}) async {
    if (errosAssinar.isNotEmpty) throw errosAssinar.removeAt(0);
    final a = AssinaturaVideo(
      uploadUrl: 'https://api.cloudinary.com/v1_1/c/video/upload',
      campos: {'signature': 'assinatura-${assinaturas.length + 1}'},
      publicId: 'videos/ana/${assinaturas.length + 1}',
      expiraEm: expiraEm,
      reduzidoNoUpload: tamanho <= 40 * 1024 * 1024,
      duracaoMaxima: 30,
      tamanhoMaximo: 104857600,
    );
    assinaturas.add(a);
    return a;
  }

  @override
  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  }) async {
    envios.add(assinatura);
    for (final p in progressos) {
      aoProgredir?.call(p);
    }
    final segurar = segurarEnvio;
    if (segurar != null) {
      final motivo = await Future.any([
        segurar.future.then((_) => 'segue'),
        ?cancelamento?.then((_) => 'cancelado'),
      ]);
      if (motivo == 'cancelado') throw const EnvioVideoCanceladoException();
    }
    if (errosEnviar.isNotEmpty) throw errosEnviar.removeAt(0);
    return urlEnviada;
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
    publicados.add({
      'videoUrl': videoUrl,
      'descricao': descricao,
      'localTexto': localTexto,
      'avaliacaoNota': avaliacaoNota,
      'pontoId': pontoId,
      'tags': tags,
    });
    if (errosPublicar.isNotEmpty) throw errosPublicar.removeAt(0);
    return Publicacao(
      id: 'video-novo',
      autorId: 'ana',
      autorNome: '',
      imagemUrl:
          'https://res.cloudinary.com/c/video/upload/v1/videos/ana/1.jpg',
      videoUrl: videoUrl,
      videoDuracao: 12,
      videoLargura: 720,
      videoAltura: 1280,
      criadoEm: DateTime(2026, 12, 11),
      atualizadoEm: DateTime(2026, 12, 11),
    );
  }

  @override
  Future<PagedResult<Publicacao>> listar({
    int pagina = 1,
    int porPagina = 10,
  }) => throw UnimplementedError();
}
