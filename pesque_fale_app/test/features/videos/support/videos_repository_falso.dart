import 'dart:async';

import 'package:pesque_fale_app/core/data/paged_result.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository.dart';
import 'package:pesque_fale_app/features/videos/domain/arquivo_video.dart';
import 'package:pesque_fale_app/features/videos/domain/assinatura_video.dart';

Publicacao videoDeTeste(int i, {String? autorNome, String? descricao}) {
  final data = DateTime(2026, 12, 11, 10).subtract(Duration(hours: i));
  return Publicacao(
    id: 'v$i',
    autorId: 'autor-$i',
    autorNome: autorNome ?? 'Pescador $i',
    descricao: descricao,
    imagemUrl: 'https://res.cloudinary.com/c/video/upload/v1/videos/a/$i.jpg',
    videoUrl: 'https://res.cloudinary.com/c/video/upload/v1/videos/a/$i.mp4',
    videoDuracao: 12,
    videoLargura: 720,
    videoAltura: 1280,
    curtidasCount: i,
    criadoEm: data,
    atualizadoEm: data,
  );
}

class VideosRepositoryFalso implements VideosRepository {
  VideosRepositoryFalso(this.todos);

  final List<Publicacao> todos;
  final paginasPedidas = <int>[];
  Object? erro;
  Completer<void>? segurar;

  @override
  Future<PagedResult<Publicacao>> listar({
    int pagina = 1,
    int porPagina = 10,
  }) async {
    paginasPedidas.add(pagina);
    await segurar?.future;
    final e = erro;
    if (e != null) throw e;
    final inicio = (pagina - 1) * porPagina;
    final fim = (inicio + porPagina).clamp(0, todos.length);
    return PagedResult(
      items: inicio >= todos.length ? const [] : todos.sublist(inicio, fim),
      total: todos.length,
      pagina: pagina,
      porPagina: porPagina,
    );
  }

  @override
  Future<AssinaturaVideo> assinar({required int tamanho}) =>
      throw UnimplementedError();

  @override
  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  }) => throw UnimplementedError();

  @override
  Future<Publicacao> publicar({
    required String videoUrl,
    String? descricao,
    String? localTexto,
    double? avaliacaoNota,
    String? pontoId,
    List<String> tags = const [],
  }) => throw UnimplementedError();
}
