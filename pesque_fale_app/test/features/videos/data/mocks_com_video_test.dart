import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/feed/data/publicacoes_repository_mock.dart';
import 'package:pesque_fale_app/features/perfil/data/perfil_repository_mock.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository_mock.dart';

void main() {
  test('o feed do mock tem vídeos com capa e duração', () async {
    final pagina = await PublicacoesRepositoryMock().listar();
    final videos = pagina.items.where((p) => p.ehVideo).toList();

    expect(videos.map((p) => p.id), ['pub-2', 'pub-5']);
    for (final v in videos) {
      expect(VideosRepositoryMock.amostras, contains(v.videoUrl));
      expect(v.imagemUrl, isNotNull);
      expect(v.videoDuracao, 10);
    }
    expect(pagina.items, hasLength(12));
  });

  test('a galeria da Ana no mock tem um vídeo', () async {
    final perfil = await PerfilRepositoryMock().buscarPerfil(
      'mock-id',
      meuId: 'mock-id',
    );

    expect(perfil.publicacoes.where((p) => p.ehVideo).map((p) => p.id), [
      'ana-post-1',
    ]);
  });
}
