import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/providers/mutuos_sem_conversa_provider.dart';

import '../support/fakes_mutuos.dart';

void main() {
  late FakeMutuosRepository repo;
  late MutuosSemConversaProvider provider;

  setUp(() {
    repo = FakeMutuosRepository(contatos: mutuosNumerados(25));
    provider = MutuosSemConversaProvider(repository: repo, porPagina: 10);
  });

  test('começa carregando e carrega a primeira página', () async {
    expect(provider.status, StatusMutuos.carregando);

    await provider.carregarInicial();

    expect(provider.status, StatusMutuos.carregado);
    expect(provider.itens, hasLength(10));
    expect(provider.hasMore, isTrue);
    expect(repo.chamadas, [(1, 10)]);
  });

  test('carregarMais traz as próximas páginas até acabar', () async {
    await provider.carregarInicial();
    await provider.carregarMais();
    await provider.carregarMais();

    expect(provider.itens, hasLength(25));
    expect(provider.hasMore, isFalse);
    expect(repo.chamadas, [(1, 10), (2, 10), (3, 10)]);

    await provider.carregarMais();
    expect(repo.chamadas, hasLength(3));
  });

  test('não repete a busca enquanto uma página está carregando', () async {
    await provider.carregarInicial();
    repo.pendente = Completer<void>();

    final primeira = provider.carregarMais();
    expect(provider.carregandoMais, isTrue);
    await provider.carregarMais();
    await provider.carregarInicial();

    repo.pendente!.complete();
    await primeira;
    expect(repo.chamadas, [(1, 10), (2, 10)]);
    expect(provider.carregandoMais, isFalse);
  });

  test('não duplica quem já está na lista', () async {
    await provider.carregarInicial();
    repo.contatos = [repo.contatos.first, ...repo.contatos];

    await provider.carregarMais();

    final ids = provider.itens.map((c) => c.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('com duplicado descartado, para depois da última página', () async {
    final contatos = mutuosNumerados(25);
    contatos[10] = contatos[0];
    repo.contatos = contatos;

    await provider.carregarInicial();
    await provider.carregarMais();
    await provider.carregarMais();

    expect(provider.itens, hasLength(24));
    expect(provider.hasMore, isFalse);

    await provider.carregarMais();
    expect(repo.chamadas, [(1, 10), (2, 10), (3, 10)]);
  });

  test(
    'página incompleta encerra mesmo se o total disser que há mais',
    () async {
      repo.contatos = mutuosNumerados(5);
      repo.totalInformado = 30;

      await provider.carregarInicial();

      expect(provider.itens, hasLength(5));
      expect(provider.hasMore, isFalse);
      await provider.carregarMais();
      expect(repo.chamadas, hasLength(1));
    },
  );

  test('erro na primeira página vira status de erro', () async {
    repo.erro = const NetworkException();

    await provider.carregarInicial();

    expect(provider.status, StatusMutuos.erro);
    expect(provider.itens, isEmpty);
    expect(provider.hasMore, isFalse);
  });

  test('tentar de novo depois do erro carrega a lista', () async {
    repo.erro = const NetworkException();
    await provider.carregarInicial();

    repo.erro = null;
    await provider.carregarInicial();

    expect(provider.status, StatusMutuos.carregado);
    expect(provider.itens, hasLength(10));
  });

  test(
    'erro no carregarMais mantém a lista e permite tentar de novo',
    () async {
      await provider.carregarInicial();
      repo.erro = const InternalServerException();

      await provider.carregarMais();

      expect(provider.status, StatusMutuos.carregado);
      expect(provider.itens, hasLength(10));
      expect(provider.falhouCarregarMais, isTrue);
      expect(provider.hasMore, isTrue);

      repo.erro = null;
      await provider.carregarMais();

      expect(provider.itens, hasLength(20));
      expect(provider.falhouCarregarMais, isFalse);
    },
  );

  test('terminar a busca depois do dispose não quebra', () async {
    repo.pendente = Completer<void>();
    final busca = provider.carregarInicial();

    provider.dispose();
    repo.pendente!.complete();

    await busca;
  });
}
