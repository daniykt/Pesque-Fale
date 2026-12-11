import 'dart:async';

import '../../../core/data/paged_result.dart';
import '../../feed/domain/publicacao.dart';
import '../domain/arquivo_video.dart';
import '../domain/assinatura_video.dart';
import 'videos_exceptions.dart';
import 'videos_repository.dart';

class VideosRepositoryMock implements VideosRepository {
  VideosRepositoryMock({
    this.atraso = const Duration(milliseconds: 400),
    this.passoEnvio = const Duration(milliseconds: 150),
  });

  final Duration atraso;
  final Duration passoEnvio;

  static const limiteDiario = 3;
  static const tamanhoMaximo = 100 * 1024 * 1024;

  static const _amostras = [
    'https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4',
    'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
  ];

  static final DateTime _agora = DateTime(2026, 5, 28, 18, 13, 31);

  final List<Publicacao> _videos = List.generate(6, (i) {
    final ehMinha = i == 1;
    return Publicacao(
      id: 'video-$i',
      autorId: ehMinha ? 'mock-id' : 'autor-$i',
      autorNome: ehMinha ? 'Ana Pescadora' : 'Pescador ${i + 1}',
      autorUsername: ehMinha ? 'ana_pesca' : 'pescador_$i',
      autorFoto: 'https://picsum.photos/seed/autor-$i/100/100',
      descricao: 'Vídeo de pescaria número ${i + 1}.',
      imagemUrl: 'https://picsum.photos/seed/video-$i/720/1280',
      videoUrl: _amostras[i % _amostras.length],
      videoDuracao: i.isEven ? 7.5 : 12.0,
      videoLargura: 720,
      videoAltura: 1280,
      tags: i.isEven ? const ['tilapia'] : const [],
      curtidasCount: 3 + i,
      comentariosCount: i,
      criadoEm: _agora.subtract(Duration(hours: i * 5)),
      atualizadoEm: _agora.subtract(Duration(hours: i * 5)),
    );
  });

  int _assinaturas = 0;
  int _proximoId = 0;

  @override
  Future<AssinaturaVideo> assinar({required int tamanho}) async {
    await Future.delayed(atraso);
    if (tamanho > tamanhoMaximo) {
      throw const VideoRecusadoException('O vídeo deve ter no máximo 100 MB.');
    }
    if (_assinaturas >= limiteDiario) {
      throw const LimiteVideosException(
        'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
      );
    }
    _assinaturas++;
    return AssinaturaVideo(
      uploadUrl: 'https://mock.cloudinary/video/upload',
      campos: const {},
      publicId: 'videos/mock-id/mock-$_assinaturas',
      expiraEm: DateTime.now().add(const Duration(hours: 1)),
      reduzidoNoUpload: tamanho <= 40 * 1024 * 1024,
      duracaoMaxima: 30,
      tamanhoMaximo: tamanhoMaximo,
    );
  }

  @override
  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  }) async {
    var cancelado = false;
    unawaited(cancelamento?.whenComplete(() => cancelado = true));
    for (var passo = 1; passo <= 10; passo++) {
      await Future.delayed(passoEnvio);
      if (cancelado) throw const EnvioVideoCanceladoException();
      aoProgredir?.call(passo / 10);
    }
    return _amostras[_proximoId % _amostras.length];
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
    await Future.delayed(atraso);
    final agora = DateTime.now();
    final publicacao = Publicacao(
      id: 'video-novo-${_proximoId++}',
      autorId: 'mock-id',
      autorNome: 'Ana Pescadora',
      autorUsername: 'ana_pesca',
      descricao: descricao,
      imagemUrl: 'https://picsum.photos/seed/video-novo-$_proximoId/720/1280',
      videoUrl: videoUrl,
      videoDuracao: 10,
      videoLargura: 720,
      videoAltura: 1280,
      localTexto: localTexto,
      avaliacaoNota: avaliacaoNota,
      pontoId: pontoId,
      tags: tags,
      criadoEm: agora,
      atualizadoEm: agora,
    );
    _videos.insert(0, publicacao);
    return publicacao;
  }

  @override
  Future<PagedResult<Publicacao>> listar({
    int pagina = 1,
    int porPagina = 10,
  }) async {
    await Future.delayed(atraso);
    final inicio = (pagina - 1) * porPagina;
    final fim = (inicio + porPagina).clamp(0, _videos.length);
    return PagedResult(
      items: inicio >= _videos.length ? const [] : _videos.sublist(inicio, fim),
      total: _videos.length,
      pagina: pagina,
      porPagina: porPagina,
    );
  }
}
