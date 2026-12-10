import 'dart:async';

import 'package:pesque_fale_app/features/chat/data/mutuos_repository.dart';
import 'package:pesque_fale_app/features/chat/domain/contato_mutuo.dart';

class FakeMutuosRepository implements MutuosRepository {
  FakeMutuosRepository({List<ContatoMutuo>? contatos})
    : contatos = contatos ?? [];

  List<ContatoMutuo> contatos;
  final List<(int, int)> chamadas = [];
  Completer<void>? pendente;
  Object? erro;
  int? totalInformado;

  @override
  Future<PaginaMutuos> listarSemConversa({
    required int pagina,
    required int porPagina,
  }) async {
    chamadas.add((pagina, porPagina));
    if (pendente != null) await pendente!.future;
    if (erro != null) throw erro!;
    return PaginaMutuos(
      itens: contatos.skip((pagina - 1) * porPagina).take(porPagina).toList(),
      total: totalInformado ?? contatos.length,
    );
  }
}

ContatoMutuo mutuoCom(String nome, {String? id}) => ContatoMutuo(
  id: id ?? 'user-$nome',
  nome: nome,
  username: nome.toLowerCase(),
);

List<ContatoMutuo> mutuosNumerados(int quantidade) => [
  for (var i = 1; i <= quantidade; i++)
    mutuoCom('Pessoa ${i.toString().padLeft(2, '0')}'),
];
