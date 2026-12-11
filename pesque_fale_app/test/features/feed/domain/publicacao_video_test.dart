import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';

void main() {
  final jsonVideo = {
    'id': 'v1',
    'autorId': 'user-1',
    'autorNome': 'Ana',
    'imagemUrl':
        'https://res.cloudinary.com/c/video/upload/so_0/v1/videos/a/b.jpg',
    'videoUrl': 'https://res.cloudinary.com/c/video/upload/v1/videos/a/b.mp4',
    'videoDuracao': 12.4,
    'videoLargura': 720,
    'videoAltura': 1280,
  };

  test('lê os campos do vídeo', () {
    final p = Publicacao.fromJson(jsonVideo);

    expect(p.ehVideo, isTrue);
    expect(p.videoUrl, jsonVideo['videoUrl']);
    expect(p.imagemUrl, jsonVideo['imagemUrl']);
    expect(p.videoDuracao, 12.4);
    expect(p.videoLargura, 720);
    expect(p.videoAltura, 1280);
  });

  test('duração inteira vira double e dimensões double viram int', () {
    final p = Publicacao.fromJson({
      ...jsonVideo,
      'videoDuracao': 30,
      'videoLargura': 720.0,
      'videoAltura': 1280.0,
    });

    expect(p.videoDuracao, 30.0);
    expect(p.videoLargura, 720);
    expect(p.videoAltura, 1280);
  });

  test('publicação de foto e API sem a 014 não são vídeo', () {
    final foto = Publicacao.fromJson({
      'id': 'f1',
      'autorId': 'user-1',
      'imagemUrl': 'https://x/foto.jpg',
    });
    final semColunas = Publicacao.fromJson({
      'id': 'f2',
      'autorId': 'user-1',
      'imagemUrl': 'https://x/foto.jpg',
      'videoUrl': null,
      'videoDuracao': null,
      'videoLargura': null,
      'videoAltura': null,
    });

    for (final p in [foto, semColunas]) {
      expect(p.ehVideo, isFalse);
      expect(p.videoUrl, isNull);
      expect(p.videoDuracao, isNull);
      expect(p.videoLargura, isNull);
      expect(p.videoAltura, isNull);
    }
    expect(
      Publicacao.fromJson({'id': 'f3', 'autorId': 'u', 'videoUrl': ''}).ehVideo,
      isFalse,
    );
  });

  test('copyWith mantém o vídeo ao curtir ou editar', () {
    final p = Publicacao.fromJson(jsonVideo);

    final curtida = p.copyWith(jaCurtiu: true, curtidasCount: 1);
    final editada = p.copyWith(descricao: 'Nova');

    for (final c in [curtida, editada]) {
      expect(c.ehVideo, isTrue);
      expect(c.videoUrl, p.videoUrl);
      expect(c.videoDuracao, p.videoDuracao);
      expect(c.videoLargura, p.videoLargura);
      expect(c.videoAltura, p.videoAltura);
    }
    expect(curtida.jaCurtiu, isTrue);
    expect(editada.descricao, 'Nova');
  });
}
