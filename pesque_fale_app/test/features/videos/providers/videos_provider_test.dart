import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/providers/publicacoes_store.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/providers/videos_provider.dart';

import '../support/videos_repository_falso.dart';

void main() {
  late PublicacoesStore store;

  setUp(() => store = PublicacoesStore());

  test('carrega a primeira página e pagina até o fim', () async {
    final repo = VideosRepositoryFalso(List.generate(5, videoDeTeste));
    final provider = VideosProvider(
      repository: repo,
      store: store,
      porPagina: 2,
    );

    await provider.carregar();
    expect(provider.videos.map((p) => p.id), ['v0', 'v1']);
    expect(provider.temMais, isTrue);

    await provider.carregar();
    await provider.carregar();
    expect(provider.videos.map((p) => p.id), ['v0', 'v1', 'v2', 'v3', 'v4']);
    expect(provider.temMais, isFalse);

    await provider.carregar();
    expect(repo.paginasPedidas, [1, 2, 3]);
  });

  test('o vídeo aberto vem primeiro e não se repete na lista', () async {
    final repo = VideosRepositoryFalso(List.generate(3, videoDeTeste));
    final provider = VideosProvider(
      repository: repo,
      store: store,
      inicial: videoDeTeste(1),
    );

    expect(provider.videos.map((p) => p.id), ['v1']);
    await provider.carregar();

    expect(provider.videos.map((p) => p.id), ['v1', 'v0', 'v2']);
  });

  test('abrir com um vídeo não avisa o store, que pode estar em build', () {
    var avisos = 0;
    store.addListener(() => avisos++);

    final provider = VideosProvider(
      repository: VideosRepositoryFalso(const []),
      store: store,
      inicial: videoDeTeste(1),
    );

    expect(avisos, 0);
    expect(provider.videos.map((p) => p.id), ['v1']);
    store.atualizarCurtida('v1', jaCurtiu: true, curtidasCount: 5);
    expect(provider.videos.single.curtidasCount, 1);
    store.upsert(videoDeTeste(1).copyWith(jaCurtiu: true, curtidasCount: 5));
    expect(provider.videos.single.curtidasCount, 5);
    store.remover('v1');
    expect(provider.videos, isEmpty);
  });

  test('publicação de foto como inicial é ignorada', () {
    final data = DateTime(2026, 12, 11);
    final provider = VideosProvider(
      repository: VideosRepositoryFalso(const []),
      store: store,
      inicial: Publicacao(
        id: 'f1',
        autorId: 'a',
        autorNome: 'Ana',
        imagemUrl: 'https://f.jpg',
        criadoEm: data,
        atualizadoEm: data,
      ),
    );

    expect(provider.videos, isEmpty);
    expect(store.porId('f1'), isNull);
  });

  test('curtida e exclusão feitas em outra tela aparecem na lista', () async {
    final provider = VideosProvider(
      repository: VideosRepositoryFalso(List.generate(3, videoDeTeste)),
      store: store,
    );
    await provider.carregar();
    var avisos = 0;
    provider.addListener(() => avisos++);

    store.atualizarCurtida('v0', jaCurtiu: true, curtidasCount: 9);
    store.remover('v1');

    expect(provider.videos.first.jaCurtiu, isTrue);
    expect(provider.videos.first.curtidasCount, 9);
    expect(provider.videos.map((p) => p.id), ['v0', 'v2']);
    expect(avisos, 2);
  });

  test(
    'erro guarda a mensagem e tentar de novo busca a mesma página',
    () async {
      final repo = VideosRepositoryFalso(List.generate(2, videoDeTeste))
        ..erro = const VideosIndisponiveisException(
          'Os vídeos ainda não estão disponíveis.',
        );
      final provider = VideosProvider(repository: repo, store: store);

      await provider.carregar();
      expect(provider.erro, 'Os vídeos ainda não estão disponíveis.');
      expect(provider.carregando, isFalse);

      provider.carregarMaisSePerto(0);
      expect(repo.paginasPedidas, [1]);

      repo.erro = null;
      await provider.tentarDeNovo();
      expect(provider.erro, isNull);
      expect(provider.videos, hasLength(2));
      expect(repo.paginasPedidas, [1, 1]);
    },
  );

  test('erro inesperado vira mensagem genérica', () async {
    final repo = VideosRepositoryFalso(const [])..erro = StateError('x');
    final provider = VideosProvider(repository: repo, store: store);

    await provider.carregar();

    expect(provider.erro, 'Não foi possível carregar os vídeos.');
  });

  test('carregarMaisSePerto só pede quando faltam 3 vídeos', () async {
    final repo = VideosRepositoryFalso(List.generate(20, videoDeTeste));
    final provider = VideosProvider(repository: repo, store: store);
    await provider.carregar();

    provider.carregarMaisSePerto(5);
    expect(repo.paginasPedidas, [1]);

    provider.carregarMaisSePerto(7);
    await Future<void>.delayed(Duration.zero);
    expect(repo.paginasPedidas, [1, 2]);
  });

  test('resposta depois do dispose não notifica nem lança', () async {
    final repo = VideosRepositoryFalso(List.generate(2, videoDeTeste))
      ..segurar = Completer<void>();
    final provider = VideosProvider(repository: repo, store: store);
    final carregando = provider.carregar();

    provider.dispose();
    repo.segurar!.complete();

    await expectLater(carregando, completes);
    store.remover('v0');
  });
}
