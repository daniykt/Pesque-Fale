import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_repository_mock.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/nova_sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/status_sugestao.dart';

void main() {
  late SugestoesPontoRepositoryMock repo;

  setUp(() => repo = SugestoesPontoRepositoryMock(delay: Duration.zero));

  NovaSugestaoPonto nova(String nome) => NovaSugestaoPonto(
    nome: nome,
    latitude: -21.6,
    longitude: -48.3,
    cidade: 'Matão',
    estado: 'sp',
    tipo: TipoPonto.rio,
  );

  test('minhas traz os três status, da mais nova para a mais antiga', () async {
    final pagina = await repo.listarMinhas();

    expect(
      pagina.items.map((s) => s.status).toSet(),
      StatusSugestao.values.toSet(),
    );
    final datas = pagina.items.map((s) => s.criadoEm!).toList();
    expect(datas, [...datas]..sort((a, b) => b.compareTo(a)));
    expect(pagina.items.every((s) => s.sugeridoPor?.id == 'mock-id'), isTrue);
  });

  test('a fila traz só pendentes, da mais antiga para a mais nova', () async {
    final pagina = await repo.listarParaModeracao();

    expect(pagina.items, isNotEmpty);
    expect(
      pagina.items.every((s) => s.status == StatusSugestao.pendente),
      isTrue,
    );
    final datas = pagina.items.map((s) => s.criadoEm!).toList();
    expect(datas, [...datas]..sort());
  });

  test('a 6ª pendente recebe LimiteSugestoesException', () async {
    final pendentesIniciais = (await repo.listarMinhas()).items
        .where((s) => s.status == StatusSugestao.pendente)
        .length;
    for (var i = pendentesIniciais; i < 5; i++) {
      await repo.criar(nova('Ponto $i'));
    }

    expect(
      () => repo.criar(nova('Sexto')),
      throwsA(isA<LimiteSugestoesException>()),
    );
  });

  test('criar entra como pendente nas minhas e na fila', () async {
    final criada = await repo.criar(nova('Novo ponto'));

    expect(criada.status, StatusSugestao.pendente);
    expect(criada.estado, 'SP');
    expect((await repo.listarMinhas()).items.first.id, criada.id);
    expect((await repo.listarParaModeracao()).items.last.id, criada.id);
  });

  test('aprovar cria o ponto da conta oficial e não aprova de novo', () async {
    final id = (await repo.listarParaModeracao()).items.first.id;

    final ponto = await repo.aprovar(id);

    expect(ponto.criadoPor, '69397c7f-3249-451c-98b4-6fb7dda07e3e');
    final aprovadas = await repo.listarParaModeracao(
      status: StatusSugestao.aprovada,
    );
    expect(aprovadas.items.firstWhere((s) => s.id == id).pontoId, ponto.id);
    expect(() => repo.aprovar(id), throwsA(isA<SugestaoJaModeradaException>()));
    expect(
      () => repo.rejeitar(id),
      throwsA(isA<SugestaoJaModeradaException>()),
    );
  });

  test('rejeitar grava o motivo limpo, ou nenhum', () async {
    final fila = (await repo.listarParaModeracao()).items;

    final comMotivo = await repo.rejeitar(fila[0].id, motivo: '  Já existe.  ');
    final semMotivo = await repo.rejeitar(fila[1].id, motivo: '   ');

    expect(comMotivo.status, StatusSugestao.rejeitada);
    expect(comMotivo.motivoRejeicao, 'Já existe.');
    expect(semMotivo.motivoRejeicao, isNull);
  });

  test('id inexistente recebe SugestaoNaoEncontradaException', () {
    expect(
      () => repo.aprovar('nao-existe'),
      throwsA(isA<SugestaoNaoEncontradaException>()),
    );
  });

  test('paginação usa pagina e porPagina', () async {
    final pagina = await repo.listarMinhas(pagina: 2, porPagina: 2);

    expect(pagina.items, hasLength(1));
    expect(pagina.total, 3);
    expect(pagina.temMais, isFalse);
  });
}
