import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/feed/providers/publicacoes_store.dart';
import 'package:pesque_fale_app/features/nova_publicacao/providers/nova_publicacao_provider.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';

import '../support/fakes_nova_publicacao.dart';
import '../support/videos_envio_falso.dart';

void main() {
  late AuthProvider auth;
  late PublicacoesStore store;
  late VideosEnvioFalso videos;
  late DateTime agora;

  setUp(() async {
    auth = await authLogado();
    store = PublicacoesStore();
    videos = VideosEnvioFalso();
    agora = DateTime(2026, 12, 11, 14);
  });

  NovaPublicacaoProvider provider({bool comVideos = true}) =>
      novaPublicacaoProvider(
        auth: auth,
        store: store,
        videos: comVideos ? videos : null,
        agora: () => agora,
      );

  NovaPublicacaoProvider prontoParaPublicar() {
    final p = provider()
      ..setTipoMidia(TipoMidia.video)
      ..setPonto(pontoTeste)
      ..setDescricao('  Tucunaré no rio  ')
      ..adicionarTag('rio');
    expect(p.setVideo(videoEscolhido()), isNull);
    return p;
  }

  group('escolha de Foto ou Vídeo', () {
    test('começa em Foto; Vídeo exige vídeo e local', () {
      final p = provider();
      expect(p.tipoMidia, TipoMidia.foto);
      expect(p.videosDisponiveis, isTrue);

      p
        ..setFoto(bytes: Uint8List(3), filename: 'f.jpg')
        ..setTipoMidia(TipoMidia.video);

      expect(p.fotoBytes, isNull);
      expect(p.podePublicar, isFalse);
      p.setPonto(pontoTeste);
      expect(p.podePublicar, isFalse);
      p.setVideo(videoEscolhido());
      expect(p.podePublicar, isTrue);
      expect(p.formularioSujo, isTrue);

      p.setTipoMidia(TipoMidia.foto);
      expect(p.video, isNull);
      expect(p.podePublicar, isFalse);
    });

    test('sem repositório de vídeos fica só em Foto', () {
      final p = provider(comVideos: false)..setTipoMidia(TipoMidia.video);

      expect(p.videosDisponiveis, isFalse);
      expect(p.tipoMidia, TipoMidia.foto);
    });

    test('confere duração e tamanho antes de aceitar o vídeo', () {
      final p = provider()..setTipoMidia(TipoMidia.video);

      expect(
        p.setVideo(videoEscolhido(duracao: 31)),
        'O vídeo deve ter no máximo 30 segundos.',
      );
      expect(
        p.setVideo(videoEscolhido(tamanho: 100 * 1024 * 1024 + 1)),
        'O vídeo deve ter no máximo 100 MB.',
      );
      expect(
        p.setVideo(videoEscolhido(duracao: null)),
        'Não foi possível ler este vídeo. Escolha outro vídeo.',
      );
      expect(p.video, isNull);

      expect(p.setVideo(videoEscolhido(duracao: 30.4)), isNull);
      expect(p.video, isNotNull);
    });

    test('escolherVideo mostra que está lendo e trata falha', () async {
      final p = provider()..setTipoMidia(TipoMidia.video);
      final leitura = Completer<Null>();

      final escolha = p.escolherVideo(() => leitura.future);
      expect(p.lendoVideo, isTrue);
      leitura.complete(null);
      expect(await escolha, isNull);
      expect(p.lendoVideo, isFalse);
      expect(p.video, isNull);

      expect(
        await p.escolherVideo(() async => throw StateError('x')),
        'Não foi possível abrir o vídeo. Tente de novo.',
      );
      expect(
        await p.escolherVideo(() async => videoEscolhido(duracao: 45)),
        'O vídeo deve ter no máximo 30 segundos.',
      );
      expect(await p.escolherVideo(() async => videoEscolhido()), isNull);
      expect(p.video, isNotNull);
    });
  });

  group('publicar vídeo', () {
    test('assina, envia com progresso, publica e põe no feed', () async {
      final p = prontoParaPublicar();
      final progressos = <double?>[];
      p.addListener(() => progressos.add(p.progressoEnvio));

      final criada = await p.publicar();

      expect(criada?.ehVideo, isTrue);
      expect(criada?.autorNome, 'Ana Pescadora');
      expect(p.status, StatusPublicacao.sucesso);
      expect(videos.assinaturas, hasLength(1));
      expect(videos.envios, hasLength(1));
      expect(videos.publicados.single, {
        'videoUrl': urlEnviada,
        'descricao': 'Tucunaré no rio',
        'localTexto': pontoTeste.nome,
        'avaliacaoNota': null,
        'pontoId': pontoTeste.id,
        'tags': ['rio'],
      });
      expect(progressos, containsAllInOrder([0.0, 0.25, 0.5, 1.0]));
      expect(p.progressoEnvio, isNull);
      expect(store.porId('video-novo')?.ehVideo, isTrue);
    });

    test('falha no envio: tentar de novo usa a mesma assinatura', () async {
      final p = prontoParaPublicar();
      videos.errosEnviar.add(const SemConexaoVideosException());

      expect(await p.publicar(), isNull);
      expect(p.status, StatusPublicacao.erro);
      expect(p.mensagemErro, 'Sem conexão com o servidor.');

      agora = agora.add(const Duration(minutes: 40));
      expect(await p.publicar(), isNotNull);
      expect(videos.assinaturas, hasLength(1));
      expect(videos.envios, [videos.assinaturas[0], videos.assinaturas[0]]);
    });

    test('assinatura perto de vencer pede outra antes de enviar', () async {
      final p = prontoParaPublicar();
      videos.errosEnviar.add(const SemConexaoVideosException());
      await p.publicar();

      agora = DateTime(2026, 12, 11, 14, 56);
      await p.publicar();

      expect(videos.assinaturas, hasLength(2));
      expect(videos.envios.last, same(videos.assinaturas[1]));
    });

    test(
      'Cloudinary recusando a assinatura vencida: pede outra e reenvia',
      () async {
        final p = prontoParaPublicar();
        videos.errosEnviar.add(const AssinaturaVideoExpiradaException());

        final criada = await p.publicar();

        expect(criada, isNotNull);
        expect(videos.assinaturas, hasLength(2));
        expect(videos.envios, [videos.assinaturas[0], videos.assinaturas[1]]);
      },
    );

    test(
      'vídeo enviado e criação com falha: tentar de novo não reenvia',
      () async {
        final p = prontoParaPublicar();
        videos.errosPublicar.add(
          const VideosIndisponiveisException(
            'Não foi possível conferir o vídeo agora. Tente de novo em instantes.',
          ),
        );

        expect(await p.publicar(), isNull);
        expect(
          p.mensagemErro,
          'Não foi possível conferir o vídeo agora. Tente de novo em instantes.',
        );

        expect(await p.publicar(), isNotNull);
        expect(videos.envios, hasLength(1));
        expect(videos.publicados, hasLength(2));
      },
    );

    test('vídeo recusado pela API: tentar de novo envia do começo', () async {
      final p = prontoParaPublicar();
      videos.errosPublicar.add(
        const VideoRecusadoException(
          'O envio do vídeo não terminou. Envie o vídeo de novo.',
        ),
      );

      await p.publicar();
      expect(
        p.mensagemErro,
        'O envio do vídeo não terminou. Envie o vídeo de novo.',
      );

      await p.publicar();
      expect(videos.assinaturas, hasLength(2));
      expect(videos.envios, hasLength(2));
    });

    test('limite diário e mensal mostram a mensagem da API', () async {
      for (final mensagem in [
        'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
        'Os vídeos estão temporariamente indisponíveis. Tente de novo mais tarde.',
      ]) {
        final p = prontoParaPublicar();
        videos.errosAssinar.add(LimiteVideosException(mensagem));

        expect(await p.publicar(), isNull);
        expect(p.status, StatusPublicacao.erro);
        expect(p.mensagemErro, mensagem);
        expect(videos.envios, isEmpty);
      }
    });

    test('cancelar interrompe o envio sem mensagem de erro', () async {
      final p = prontoParaPublicar();
      videos.segurarEnvio = Completer<void>();

      final envio = p.publicar();
      await Future<void>.delayed(Duration.zero);
      expect(p.podeCancelarEnvio, isTrue);
      expect(p.progressoEnvio, 1);

      p.cancelarEnvio();
      expect(await envio, isNull);

      expect(p.envioCancelado, isTrue);
      expect(p.status, StatusPublicacao.editando);
      expect(p.mensagemErro, isNull);
      expect(p.progressoEnvio, isNull);
      expect(p.podeCancelarEnvio, isFalse);
      expect(videos.publicados, isEmpty);
    });

    test('sair da tela durante o envio cancela sem avisar depois', () async {
      final p = prontoParaPublicar();
      videos.segurarEnvio = Completer<void>();

      final envio = p.publicar();
      await Future<void>.delayed(Duration.zero);
      p.dispose();

      expect(await envio, isNull);
      expect(videos.publicados, isEmpty);
    });

    test('trocar o vídeo descarta a assinatura do anterior', () async {
      final p = prontoParaPublicar();
      videos.errosEnviar.add(const SemConexaoVideosException());
      await p.publicar();

      p.setVideo(videoEscolhido(duracao: 20));
      await p.publicar();

      expect(videos.assinaturas, hasLength(2));
    });

    test('foto continua pelo upload de imagem, sem tocar nos vídeos', () async {
      final p =
          novaPublicacaoProvider(
              auth: auth,
              videos: videos,
              resposta: Publicacao(
                id: 'foto',
                autorId: 'ana',
                autorNome: 'Ana',
                imagemUrl:
                    'https://res.cloudinary.com/demo/image/upload/post.jpg',
                criadoEm: DateTime(2026, 12, 11),
                atualizadoEm: DateTime(2026, 12, 11),
              ),
            )
            ..setFoto(bytes: Uint8List(3), filename: 'f.jpg')
            ..setPonto(pontoTeste);

      expect(await p.publicar(), isNotNull);
      expect(videos.assinaturas, isEmpty);
    });
  });
}
