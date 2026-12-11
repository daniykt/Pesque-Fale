import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/providers/minhas_sugestoes_provider.dart';

import '../support/fake_sugestoes_ponto_repository.dart';

void main() {
  late FakeSugestoesPontoRepository repo;
  late MinhasSugestoesProvider provider;

  setUp(() {
    repo = FakeSugestoesPontoRepository(minhas: sugestoesNumeradas(25));
    provider = MinhasSugestoesProvider(repository: repo, porPagina: 10);
  });

  test('começa carregando e carrega a primeira página', () async {
    expect(provider.status, StatusMinhasSugestoes.carregando);

    await provider.carregarInicial();

    expect(provider.status, StatusMinhasSugestoes.carregado);
    expect(provider.itens, hasLength(10));
    expect(provider.hasMore, isTrue);
    expect(repo.chamadasMinhas, [(1, 10)]);
  });

  test('carregarMais segue o total da API até acabar', () async {
    await provider.carregarInicial();
    await provider.carregarMais();
    await provider.carregarMais();

    expect(provider.itens, hasLength(25));
    expect(provider.hasMore, isFalse);

    await provider.carregarMais();
    expect(repo.chamadasMinhas, [(1, 10), (2, 10), (3, 10)]);
  });

  test('hasMore vem dos números da API, não do tamanho da lista', () async {
    await provider.carregarInicial();
    repo.minhas = [...repo.minhas.take(10), ...repo.minhas];

    await provider.carregarMais();

    expect(provider.itens, hasLength(10));
    expect(provider.hasMore, isTrue);
  });

  test('para quando a página vem incompleta', () async {
    await provider.carregarInicial();
    repo.minhas = repo.minhas.take(15).toList();

    await provider.carregarMais();

    expect(provider.itens, hasLength(15));
    expect(provider.hasMore, isFalse);
  });

  test('erro na primeira página mostra a mensagem', () async {
    repo.erroLista = const SugestoesSemConexaoException();

    await provider.carregarInicial();

    expect(provider.status, StatusMinhasSugestoes.erro);
    expect(provider.mensagemErro, 'Sem conexão com o servidor.');
  });

  test('erro ao carregar mais mantém a lista', () async {
    await provider.carregarInicial();
    repo.erroLista = const SugestoesErroServidorException();

    await provider.carregarMais();

    expect(provider.itens, hasLength(10));
    expect(provider.falhouCarregarMais, isTrue);
    expect(provider.status, StatusMinhasSugestoes.carregado);
  });

  test('não repete a busca enquanto uma página está carregando', () async {
    await provider.carregarInicial();
    repo.pendente = Completer<void>();

    final primeira = provider.carregarMais();
    await provider.carregarMais();
    await provider.carregarInicial();

    repo.pendente!.complete();
    await primeira;
    expect(repo.chamadasMinhas, [(1, 10), (2, 10)]);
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
