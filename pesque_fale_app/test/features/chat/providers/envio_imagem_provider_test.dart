import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';
import 'package:pesque_fale_app/features/chat/providers/envio_imagem_provider.dart';

import '../support/fakes_imagem_chat.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  late FakeImagemChatRepository repository;
  late List<Mensagem> enviadas;
  late EnvioImagemProvider provider;
  late int notificacoes;

  setUp(() {
    repository = FakeImagemChatRepository();
    enviadas = [];
    notificacoes = 0;
    provider = EnvioImagemProvider(
      repository: repository,
      outroId: 'u2',
      onEnviada: enviadas.add,
    )..addListener(() => notificacoes++);
  });

  test('enquanto envia, a foto fica pendente com status enviando', () async {
    repository.segurar = true;

    final envio = provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    expect(provider.pendentes.single.status, StatusEnvioImagem.enviando);
    expect(provider.pendentes.single.bytes, bytes);
    expect(repository.envios.single.outroId, 'u2');
    expect(repository.envios.single.nomeArquivo, 'foto.jpg');

    repository.pendentes.single.complete(mensagemDeFoto());
    await envio;
  });

  test('ao terminar, tira a pendente e entrega a mensagem', () async {
    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    expect(provider.pendentes, isEmpty);
    expect(enviadas.single.id, 'm-foto');
    expect(notificacoes, 2);
  });

  test('erro da API vira status erro com a mensagem dela', () async {
    repository.erro = const FotoGrandeDemaisException();

    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    final pendente = provider.pendentes.single;
    expect(pendente.status, StatusEnvioImagem.erro);
    expect(pendente.mensagemErro, 'A foto deve ter no máximo 5 MB.');
    expect(enviadas, isEmpty);
  });

  test('erro inesperado usa a mensagem genérica', () async {
    repository.erro = Exception('boom');

    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    expect(
      provider.pendentes.single.mensagemErro,
      'Não foi possível enviar a foto.',
    );
  });

  test('tentar de novo reenvia a mesma foto e entrega a mensagem', () async {
    repository.erro = const NetworkException();
    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');
    repository.erro = null;

    await provider.tentarDeNovo(provider.pendentes.single);

    expect(repository.envios, hasLength(2));
    expect(repository.envios.last.bytes, bytes);
    expect(provider.pendentes, isEmpty);
    expect(enviadas, hasLength(1));
  });

  test('tentar de novo volta para enviando enquanto espera', () async {
    repository.erro = const NetworkException();
    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');
    repository
      ..erro = null
      ..segurar = true;

    final pendente = provider.pendentes.single;
    final envio = provider.tentarDeNovo(pendente);

    expect(pendente.status, StatusEnvioImagem.enviando);
    expect(pendente.mensagemErro, isNull);

    repository.pendentes.single.complete(mensagemDeFoto());
    await envio;
  });

  test('tentar de novo enquanto envia não manda outra vez', () async {
    repository.segurar = true;
    final envio = provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    await provider.tentarDeNovo(provider.pendentes.single);

    expect(repository.envios, hasLength(1));
    repository.pendentes.single.complete(mensagemDeFoto());
    await envio;
  });

  test('descartar tira a foto que falhou', () async {
    repository.erro = const NetworkException();
    await provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    provider.descartar(provider.pendentes.single);

    expect(provider.pendentes, isEmpty);
    expect(enviadas, isEmpty);
  });

  test('descartar enquanto envia não faz nada', () async {
    repository.segurar = true;
    final envio = provider.enviar(bytes, nomeArquivo: 'foto.jpg');

    provider.descartar(provider.pendentes.single);

    expect(provider.pendentes, hasLength(1));
    repository.pendentes.single.complete(mensagemDeFoto());
    await envio;
  });

  test('cada foto tem o seu id', () async {
    repository.segurar = true;
    final primeiro = provider.enviar(bytes, nomeArquivo: 'a.jpg');
    final segundo = provider.enviar(bytes, nomeArquivo: 'b.jpg');

    final ids = provider.pendentes.map((p) => p.id).toSet();
    expect(ids, hasLength(2));

    for (final completer in repository.pendentes) {
      completer.complete(mensagemDeFoto());
    }
    await Future.wait([primeiro, segundo]);
  });

  group('tela fechada durante o envio', () {
    test('sucesso depois do dispose não notifica nem entrega', () async {
      repository.segurar = true;
      final envio = provider.enviar(bytes, nomeArquivo: 'foto.jpg');
      final antes = notificacoes;

      provider.dispose();
      repository.pendentes.single.complete(mensagemDeFoto());

      await expectLater(envio, completes);
      expect(notificacoes, antes);
      expect(enviadas, isEmpty);
    });

    test('erro depois do dispose não notifica', () async {
      repository.segurar = true;
      final envio = provider.enviar(bytes, nomeArquivo: 'foto.jpg');
      final antes = notificacoes;

      provider.dispose();
      repository.pendentes.single.completeError(const NetworkException());

      await expectLater(envio, completes);
      expect(notificacoes, antes);
    });
  });
}
