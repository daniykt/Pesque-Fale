import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/videos/domain/arquivo_video.dart';
import 'package:pesque_fale_app/features/videos/domain/video_escolhido.dart';

VideoEscolhido _video({double? duracao = 12, int tamanho = 1024}) =>
    VideoEscolhido(
      arquivo: ArquivoVideo(
        nome: 'v.mp4',
        tamanho: tamanho,
        abrir: () => const Stream.empty(),
      ),
      duracao: duracao,
    );

void main() {
  test('aceita até 30,5 s, como a API', () {
    expect(_video(duracao: 30).problema, isNull);
    expect(_video(duracao: 30.54).problema, isNull);
    expect(
      _video(duracao: 30.56).problema,
      'O vídeo deve ter no máximo 30 segundos.',
    );
    expect(
      _video(duracao: 45).problema,
      'O vídeo deve ter no máximo 30 segundos.',
    );
  });

  test('aceita até 100 MB', () {
    expect(_video(tamanho: 100 * 1024 * 1024).problema, isNull);
    expect(
      _video(tamanho: 100 * 1024 * 1024 + 1, duracao: null).problema,
      'O vídeo deve ter no máximo 100 MB.',
    );
  });

  test('duração ou tamanho ilegível pede outro vídeo', () {
    const mensagem = 'Não foi possível ler este vídeo. Escolha outro vídeo.';
    expect(_video(duracao: null).problema, mensagem);
    expect(_video(duracao: 0).problema, mensagem);
    expect(_video(tamanho: 0).problema, mensagem);
  });

  test('resumo mostra duração e tamanho', () {
    expect(
      _video(duracao: 12.4, tamanho: 8 * 1024 * 1024).resumo,
      '0:12 · 8,0 MB',
    );
    expect(
      _video(duracao: 29.6, tamanho: 45 * 1024 * 1024).resumo,
      '0:30 · 45 MB',
    );
  });
}
