import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/data/mutuos_repository_mock.dart';

void main() {
  final repo = MutuosRepositoryMock();

  test('tem mais de uma página e vem em ordem alfabética', () async {
    final primeira = await repo.listarSemConversa(pagina: 1, porPagina: 20);

    expect(primeira.total, greaterThan(20));
    expect(primeira.itens, hasLength(20));
    final nomes = primeira.itens.map((c) => c.nome).toList();
    expect(nomes, [...nomes]..sort());
  });

  test('a última página traz só o que sobra, sem repetir', () async {
    final primeira = await repo.listarSemConversa(pagina: 1, porPagina: 20);
    final segunda = await repo.listarSemConversa(pagina: 2, porPagina: 20);

    expect(segunda.itens, hasLength(primeira.total - 20));
    final ids = {...primeira.itens, ...segunda.itens}.map((c) => c.id).toSet();
    expect(ids, hasLength(primeira.total));
  });
}
