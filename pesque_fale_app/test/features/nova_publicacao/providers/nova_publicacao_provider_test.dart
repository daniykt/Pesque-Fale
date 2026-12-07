import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/providers/feed_provider.dart';
import 'package:pesque_fale_app/features/feed/providers/publicacoes_store.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';

import '../support/fakes_nova_publicacao.dart';

Publicacao _respostaDaApi({
  String autorNome = '',
  String? autorUsername,
  String? autorFoto,
}) => Publicacao(
  id: 'nova',
  autorId: 'ana',
  autorNome: autorNome,
  autorUsername: autorUsername,
  autorFoto: autorFoto,
  imagemUrl: 'https://res.cloudinary.com/demo/image/upload/post.jpg',
  criadoEm: DateTime(2026, 11, 5),
  atualizadoEm: DateTime(2026, 11, 5),
);

void main() {
  late AuthProvider authProvider;
  late PublicacoesStore store;
  late FeedProvider feed;

  setUp(() async {
    authProvider = await authLogado();
    store = PublicacoesStore();
  });

  Future<Publicacao?> publicar(Publicacao resposta) {
    final provider =
        novaPublicacaoProvider(
            auth: authProvider,
            store: store,
            resposta: resposta,
          )
          ..setFoto(
            bytes: Uint8List.fromList([1, 2, 3]),
            filename: 'foto.jpg',
            mimeType: 'image/jpeg',
          )
          ..setPonto(pontoTeste);
    feed = provider.feedProvider;
    return provider.publicar();
  }

  test(
    'resposta da API sem autor ganha o nome e a foto do usuário logado',
    () async {
      final devolvida = await publicar(_respostaDaApi());

      final noStore = store.porId('nova')!;
      expect(noStore.autorNome, 'Ana Pescadora');
      expect(noStore.autorUsername, 'ana_pesca');
      expect(noStore.autorFoto, usuarioTeste.fotoPerfil);
      expect(feed.paraVoce.first.autorNome, 'Ana Pescadora');
      expect(feed.paraVoce.first.autorFoto, usuarioTeste.fotoPerfil);
      expect(devolvida!.autorNome, 'Ana Pescadora');
    },
  );

  test('autor que já vem da API é mantido', () async {
    await publicar(
      _respostaDaApi(
        autorNome: 'Nome da API',
        autorUsername: 'user_api',
        autorFoto: 'https://res.cloudinary.com/demo/image/upload/api.jpg',
      ),
    );

    final noStore = store.porId('nova')!;
    expect(noStore.autorNome, 'Nome da API');
    expect(noStore.autorUsername, 'user_api');
    expect(
      noStore.autorFoto,
      'https://res.cloudinary.com/demo/image/upload/api.jpg',
    );
  });

  group('sugestão do ponto mais próximo', () {
    test('preenche a sugestão sem sujar o formulário', () async {
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(Future.value(pontoProximo)),
      );
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      await provider.carregarSugestao();

      expect(provider.pontoSugerido, same(pontoProximo));
      expect(provider.pontoSelecionado, isNull);
      expect(provider.formularioSujo, isFalse);
      expect(notificacoes, 1);
    });

    test('usar a sugestão seleciona o ponto e some com ela', () async {
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(Future.value(pontoProximo)),
      );
      await provider.carregarSugestao();

      provider.usarSugestao();

      expect(provider.pontoSelecionado, same(pontoProximo));
      expect(provider.pontoSugerido, isNull);
      expect(provider.temLocalObrigatorio, isTrue);
    });

    test('escolher outro ponto pela lista some com a sugestão', () async {
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(Future.value(pontoProximo)),
      );
      await provider.carregarSugestao();

      provider.setPonto(pontoTeste);

      expect(provider.pontoSelecionado, same(pontoTeste));
      expect(provider.pontoSugerido, isNull);
    });

    test('sugestão que chega depois de escolher um ponto é ignorada', () async {
      final resposta = Completer<Ponto?>();
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(resposta.future),
      );

      final carregando = provider.carregarSugestao();
      provider.setPonto(pontoTeste);
      resposta.complete(pontoProximo);
      await carregando;

      expect(provider.pontoSelecionado, same(pontoTeste));
      expect(provider.pontoSugerido, isNull);
    });

    test('sem ponto por perto nada muda', () async {
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(Future.value(null)),
      );
      var notificacoes = 0;
      provider.addListener(() => notificacoes++);

      await provider.carregarSugestao();

      expect(provider.pontoSugerido, isNull);
      expect(notificacoes, 0);
    });

    test('tela fechada antes da resposta não quebra', () async {
      final resposta = Completer<Ponto?>();
      final provider = novaPublicacaoProvider(
        auth: authProvider,
        sugestao: FakeSugestaoPontoService(resposta.future),
      );

      final carregando = provider.carregarSugestao();
      provider.dispose();
      resposta.complete(pontoProximo);

      await expectLater(carregando, completes);
    });

    test('sem serviço de sugestão não faz nada', () async {
      final provider = novaPublicacaoProvider(auth: authProvider);

      await provider.carregarSugestao();

      expect(provider.pontoSugerido, isNull);
    });
  });
}
