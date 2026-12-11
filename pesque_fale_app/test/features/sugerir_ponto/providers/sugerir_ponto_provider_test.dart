import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/clima/data/localizacao_service.dart';
import 'package:pesque_fale_app/features/feed/data/upload_publicacao_imagem_exceptions.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/sugerir_ponto_provider.dart';

import '../support/fake_sugestoes_ponto_repository.dart';
import '../support/fakes_sugerir_ponto.dart';

void main() {
  late FakeSugestoesPontoRepository repo;
  late FakeUploadImagem upload;
  late FakeLocalizacao localizacao;
  late SugerirPontoProvider provider;

  setUp(() {
    repo = FakeSugestoesPontoRepository();
    upload = FakeUploadImagem();
    localizacao = FakeLocalizacao();
    provider = SugerirPontoProvider(
      repository: repo,
      uploadRepository: upload,
      localizacao: localizacao,
    );
  });

  void preencher() {
    provider
      ..setNome('  Pesqueiro do Zé ')
      ..setTipo(TipoPonto.pesqueiro)
      ..setCidade(' Matão ')
      ..setEstado('SP')
      ..marcarLocal(-21.61, -48.36);
  }

  group('validação', () {
    test('formulário vazio aponta todos os campos obrigatórios', () async {
      final resultado = await provider.enviar();

      expect(resultado, isNull);
      expect(provider.status, StatusSugerirPonto.erro);
      expect(provider.mensagemErro, 'Confira os campos destacados.');
      expect(provider.errosPorCampo.keys, {
        'nome',
        'tipo',
        'cidade',
        'estado',
        'local',
      });
      expect(repo.criadas, isEmpty);
    });

    test('nome com 1 caractere útil é recusado', () {
      preencher();
      provider.setNome(' a ');

      expect(provider.validar().keys, ['nome']);
    });

    test('mexer no campo apaga só o erro dele', () async {
      await provider.enviar();
      provider.setNome('Lagoa Azul');

      expect(provider.erroDe('nome'), isNull);
      expect(provider.erroDe('cidade'), isNotNull);
    });

    test('marcar no mapa apaga o erro do local', () async {
      await provider.enviar();
      provider.marcarLocal(-21.6, -48.3);

      expect(provider.erroDe('local'), isNull);
      expect(provider.temLocal, isTrue);
    });

    test('descrição é cortada no limite de 1000 caracteres', () {
      provider.setDescricao('x' * 1200);

      expect(provider.descricao.length, SugerirPontoProvider.limiteDescricao);
    });

    test('a lista de estados tem as 27 UFs', () {
      expect(SugerirPontoProvider.estados.toSet(), hasLength(27));
    });
  });

  group('enviar', () {
    test('sem foto envia os dados limpos e não chama o upload', () async {
      preencher();
      provider.setDescricao('  Tem tilápia  ');

      final sugestao = await provider.enviar();

      expect(sugestao, isNotNull);
      expect(provider.status, StatusSugerirPonto.sucesso);
      expect(provider.formularioSujo, isFalse);
      expect(upload.enviados, isEmpty);
      final json = repo.criadas.single.toJson();
      expect(json, {
        'nome': 'Pesqueiro do Zé',
        'descricao': 'Tem tilápia',
        'latitude': -21.61,
        'longitude': -48.36,
        'cidade': 'Matão',
        'estado': 'SP',
        'tipo': 'pesqueiro',
      });
    });

    test('com foto, sobe a imagem antes e manda a URL na sugestão', () async {
      preencher();
      provider.setFoto(
        bytes: Uint8List.fromList([1, 2, 3]),
        filename: 'lago.png',
        mimeType: 'image/png',
      );

      await provider.enviar();

      expect(upload.enviados, ['lago.png']);
      expect(
        repo.criadas.single.fotoUrl,
        'https://res.cloudinary.com/teste/publicacoes/lago.png',
      );
    });

    test(
      'ao tentar de novo depois de erro na API, não sobe a foto outra vez',
      () async {
        preencher();
        provider.setFoto(
          bytes: Uint8List.fromList([1]),
          filename: 'a.jpg',
          mimeType: 'image/jpeg',
        );
        repo.erroCriar = const SugestoesSemConexaoException();

        await provider.enviar();
        expect(provider.mensagemErro, 'Sem conexão com o servidor.');

        repo.erroCriar = null;
        await provider.enviar();

        expect(upload.enviados, ['a.jpg']);
        expect(repo.criadas, hasLength(2));
        expect(provider.status, StatusSugerirPonto.sucesso);
      },
    );

    test('trocar a foto depois do upload sobe a nova', () async {
      preencher();
      provider.setFoto(
        bytes: Uint8List.fromList([1]),
        filename: 'a.jpg',
        mimeType: 'image/jpeg',
      );
      repo.erroCriar = const SugestoesSemConexaoException();
      await provider.enviar();

      provider.setFoto(
        bytes: Uint8List.fromList([2]),
        filename: 'b.jpg',
        mimeType: 'image/jpeg',
      );
      repo.erroCriar = null;
      await provider.enviar();

      expect(upload.enviados, ['a.jpg', 'b.jpg']);
      expect(repo.criadas.last.fotoUrl, endsWith('b.jpg'));
    });

    test('remover a foto envia sem fotoUrl', () async {
      preencher();
      provider
        ..setFoto(
          bytes: Uint8List.fromList([1]),
          filename: 'a.jpg',
          mimeType: 'image/jpeg',
        )
        ..removerFoto();

      await provider.enviar();

      expect(upload.enviados, isEmpty);
      expect(repo.criadas.single.fotoUrl, isNull);
    });

    test('limite de 5 pendentes mostra a mensagem da API', () async {
      preencher();
      repo.erroCriar = const LimiteSugestoesException();

      await provider.enviar();

      expect(provider.status, StatusSugerirPonto.erro);
      expect(
        provider.mensagemErro,
        'Você já tem 5 sugestões em análise. Aguarde a resposta antes de enviar outra.',
      );
    });

    test('foto grande não chega a criar a sugestão', () async {
      preencher();
      provider.setFoto(
        bytes: Uint8List.fromList([1]),
        filename: 'a.jpg',
        mimeType: 'image/jpeg',
      );
      upload.erro = const UploadArquivoMuitoGrandeException();

      await provider.enviar();

      expect(
        provider.mensagemErro,
        'A imagem é maior que 5MB. Escolha uma menor.',
      );
      expect(repo.criadas, isEmpty);
    });

    test('formato de foto inválido', () async {
      preencher();
      provider.setFoto(
        bytes: Uint8List.fromList([1]),
        filename: 'a.gif',
        mimeType: 'image/gif',
      );
      upload.erro = const UploadFormatoInvalidoException();

      await provider.enviar();

      expect(provider.mensagemErro, 'Formato inválido. Use JPG, PNG ou WEBP.');
    });

    test('erro inesperado vira mensagem genérica', () async {
      preencher();
      repo.erroCriar = StateError('x');

      await provider.enviar();

      expect(
        provider.mensagemErro,
        'Não foi possível enviar a sugestão. Tente novamente.',
      );
    });

    test('segundo toque enquanto envia não cria outra sugestão', () async {
      preencher();
      repo.pendente = Completer<void>();

      final primeiro = provider.enviar();
      final segundo = await provider.enviar();
      repo.pendente!.complete();
      await primeiro;

      expect(segundo, isNull);
      expect(repo.criadas, hasLength(1));
    });
  });

  group('usar minha localização', () {
    test('marca o local com a posição do aparelho e pede permissão', () async {
      await provider.enviar();

      final motivo = await provider.usarMinhaLocalizacao();

      expect(motivo, isNull);
      expect(localizacao.pedidos, [true]);
      expect(provider.latitude, -21.6);
      expect(provider.longitude, -48.3);
      expect(provider.erroDe('local'), isNull);
      expect(provider.formularioSujo, isTrue);
      expect(provider.buscandoLocalizacao, isFalse);
    });

    test('sem permissão devolve o motivo e não marca nada', () async {
      localizacao.resultado = const LocalizacaoIndisponivel(
        MotivoSemLocalizacao.negadaParaSempre,
      );

      final motivo = await provider.usarMinhaLocalizacao();

      expect(motivo, MotivoSemLocalizacao.negadaParaSempre);
      expect(provider.temLocal, isFalse);
    });

    test('indica que está buscando enquanto espera o GPS', () async {
      localizacao.segurar = Completer<void>();

      final futuro = provider.usarMinhaLocalizacao();
      expect(provider.buscandoLocalizacao, isTrue);
      expect(await provider.usarMinhaLocalizacao(), isNull);

      localizacao.segurar!.complete();
      await futuro;
      expect(provider.buscandoLocalizacao, isFalse);
      expect(localizacao.pedidos, hasLength(1));
    });
  });

  group('depois do dispose', () {
    test('envio que termina depois não avisa a tela', () async {
      preencher();
      repo.pendente = Completer<void>();
      var avisos = 0;
      provider.addListener(() => avisos++);

      final futuro = provider.enviar();
      final antes = avisos;
      provider.dispose();
      repo.pendente!.complete();
      await futuro;

      expect(avisos, antes);
    });

    test('localização que chega depois não avisa a tela', () async {
      localizacao.segurar = Completer<void>();
      var avisos = 0;
      provider.addListener(() => avisos++);

      final futuro = provider.usarMinhaLocalizacao();
      final antes = avisos;
      provider.dispose();
      localizacao.segurar!.complete();
      await futuro;

      expect(avisos, antes);
    });
  });
}
