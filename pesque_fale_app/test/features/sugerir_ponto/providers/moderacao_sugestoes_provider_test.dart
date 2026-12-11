import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/moderacao_sugestoes_provider.dart';

import '../support/fake_sugestoes_ponto_repository.dart';

void main() {
  late FakeSugestoesPontoRepository repo;
  late ModeracaoSugestoesProvider provider;

  setUp(() {
    repo = FakeSugestoesPontoRepository(fila: sugestoesNumeradas(25));
    provider = ModeracaoSugestoesProvider(repository: repo, porPagina: 10);
  });

  List<String> ids() => provider.itens.map((s) => s.id).toList();

  test('carrega a primeira página da fila com o total', () async {
    await provider.carregarInicial();

    expect(provider.status, StatusModeracao.carregado);
    expect(provider.itens, hasLength(10));
    expect(provider.total, 25);
    expect(provider.hasMore, isTrue);
  });

  test('aprovar tira o item da lista e diminui o total', () async {
    await provider.carregarInicial();

    final erro = await provider.aprovar('s1');

    expect(erro, isNull);
    expect(ids(), isNot(contains('s1')));
    expect(provider.total, 24);
    expect(repo.moderacoes, [('aprovar', 's1', null)]);
  });

  test('rejeitar manda o motivo e tira o item', () async {
    await provider.carregarInicial();

    final erro = await provider.rejeitar('s2', motivo: 'Já existe.');

    expect(erro, isNull);
    expect(ids(), isNot(contains('s2')));
    expect(repo.moderacoes, [('rejeitar', 's2', 'Já existe.')]);
  });

  test(
    'já analisada por outro admin: tira o item e devolve a mensagem',
    () async {
      await provider.carregarInicial();
      repo.erroModeracao = const SugestaoJaModeradaException();

      final erro = await provider.aprovar('s1');

      expect(erro, 'Esta sugestão já foi analisada.');
      expect(ids(), isNot(contains('s1')));
      expect(provider.total, 24);
    },
  );

  test('sugestão que sumiu: tira o item e devolve a mensagem', () async {
    await provider.carregarInicial();
    repo.erroModeracao = const SugestaoNaoEncontradaException();

    final erro = await provider.rejeitar('s1');

    expect(erro, 'Sugestão não encontrada.');
    expect(ids(), isNot(contains('s1')));
  });

  test('falha de rede mantém o item e devolve a mensagem', () async {
    await provider.carregarInicial();
    repo.erroModeracao = const SugestoesSemConexaoException();

    final erro = await provider.aprovar('s1');

    expect(erro, 'Sem conexão com o servidor.');
    expect(ids(), contains('s1'));
    expect(provider.total, 25);
    expect(provider.estaModerando('s1'), isFalse);
  });

  test('não modera o mesmo item duas vezes ao mesmo tempo', () async {
    await provider.carregarInicial();
    repo.pendente = Completer<void>();

    final primeira = provider.aprovar('s1');
    expect(provider.estaModerando('s1'), isTrue);
    final segunda = await provider.rejeitar('s1');

    repo.pendente!.complete();
    expect(await primeira, isNull);
    expect(segunda, isNotNull);
    expect(repo.moderacoes, [('aprovar', 's1', null)]);
    expect(provider.estaModerando('s1'), isFalse);
  });

  test('depois de moderar, carregarMais não pula nenhuma pendente', () async {
    await provider.carregarInicial();
    for (final id in ['s1', 's2', 's3']) {
      await provider.aprovar(id);
    }

    for (var i = 0; i < 5 && provider.hasMore; i++) {
      await provider.carregarMais();
    }

    expect(ids(), [for (var i = 4; i <= 25; i++) 's$i']);
    expect(provider.hasMore, isFalse);
    expect(repo.chamadasFila, [(1, 10), (1, 10), (2, 10), (3, 10)]);
  });

  test('hasMore vem dos números da API, não do tamanho da lista', () async {
    await provider.carregarInicial();
    repo.fila = [...repo.fila.take(10), ...repo.fila];

    await provider.carregarMais();

    expect(provider.itens, hasLength(10));
    expect(provider.hasMore, isTrue);
  });

  test('erro na fila mostra a mensagem', () async {
    repo.erroLista = const SugestoesSemPermissaoException();

    await provider.carregarInicial();

    expect(provider.status, StatusModeracao.erro);
    expect(provider.mensagemErro, 'Só administradores podem fazer isso.');
  });

  test('terminar a moderação depois do dispose não notifica', () async {
    await provider.carregarInicial();
    var notificacoes = 0;
    provider.addListener(() => notificacoes++);
    repo.pendente = Completer<void>();
    final moderacao = provider.aprovar('s1');
    final antes = notificacoes;

    provider.dispose();
    repo.pendente!.complete();
    await moderacao;

    expect(notificacoes, antes);
  });

  test('terminar a busca depois do dispose não notifica', () async {
    var notificacoes = 0;
    provider.addListener(() => notificacoes++);
    repo.pendente = Completer<void>();
    final busca = provider.carregarInicial();
    final antes = notificacoes;

    provider.dispose();
    repo.pendente!.complete();
    await busca;

    expect(notificacoes, antes);
  });
}
