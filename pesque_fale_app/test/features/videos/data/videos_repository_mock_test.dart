import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository_mock.dart';
import 'package:pesque_fale_app/features/videos/domain/arquivo_video.dart';

void main() {
  VideosRepositoryMock repo() =>
      VideosRepositoryMock(atraso: Duration.zero, passoEnvio: Duration.zero);

  final arquivo = ArquivoVideo(
    nome: 'v.mp4',
    tamanho: 10,
    abrir: () => const Stream.empty(),
  );

  test('lista só vídeos, com paginação', () async {
    final r = repo();

    final p1 = await r.listar(porPagina: 4);
    final p2 = await r.listar(pagina: 2, porPagina: 4);
    final p3 = await r.listar(pagina: 3, porPagina: 4);

    expect(p1.items, hasLength(4));
    expect(p2.items, hasLength(2));
    expect(p3.items, isEmpty);
    expect(p1.total, 6);
    expect([...p1.items, ...p2.items].every((p) => p.ehVideo), isTrue);
  });

  test('o quarto vídeo do dia esbarra no limite', () async {
    final r = repo();
    for (var i = 0; i < 3; i++) {
      await r.assinar(tamanho: 10);
    }

    await expectLater(
      r.assinar(tamanho: 10),
      throwsA(
        isA<LimiteVideosException>().having(
          (e) => e.mensagem,
          'mensagem',
          'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
        ),
      ),
    );
  });

  test('vídeo acima de 100 MB é recusado', () async {
    await expectLater(
      repo().assinar(tamanho: 100 * 1024 * 1024 + 1),
      throwsA(isA<VideoRecusadoException>()),
    );
  });

  test('envio informa o progresso e publicar põe o vídeo no topo', () async {
    final r = repo();
    final progressos = <double>[];
    final assinatura = await r.assinar(tamanho: 10);

    final url = await r.enviar(
      arquivo,
      assinatura,
      aoProgredir: progressos.add,
    );
    final p = await r.publicar(videoUrl: url, descricao: 'Novo');
    final lista = await r.listar();

    expect(progressos.last, 1.0);
    expect(p.ehVideo, isTrue);
    expect(lista.items.first.id, p.id);
    expect(lista.total, 7);
  });

  test('cancelar interrompe o envio', () async {
    final r = VideosRepositoryMock(
      atraso: Duration.zero,
      passoEnvio: const Duration(milliseconds: 5),
    );
    final cancelar = Completer<void>();
    final assinatura = await r.assinar(tamanho: 10);

    final envio = r.enviar(
      arquivo,
      assinatura,
      aoProgredir: (_) {
        if (!cancelar.isCompleted) cancelar.complete();
      },
      cancelamento: cancelar.future,
    );

    await expectLater(envio, throwsA(isA<EnvioVideoCanceladoException>()));
  });
}
