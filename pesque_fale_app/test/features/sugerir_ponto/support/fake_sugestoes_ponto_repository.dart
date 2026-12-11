import 'dart:async';

import 'package:pesque_fale_app/core/data/paged_result.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/ponto.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_exceptions.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_repository.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/nova_sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/status_sugestao.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/sugestao_ponto.dart';

SugestaoPonto sugestaoTeste(String id) => SugestaoPonto(
  id: id,
  nome: 'Sugestão $id',
  latitude: -21.6,
  longitude: -48.3,
  cidade: 'Matão',
  estado: 'SP',
  tipo: TipoPonto.rio,
);

List<SugestaoPonto> sugestoesNumeradas(int quantidade) => [
  for (var i = 1; i <= quantidade; i++) sugestaoTeste('s$i'),
];

class FakeSugestoesPontoRepository implements SugestoesPontoRepository {
  FakeSugestoesPontoRepository({
    List<SugestaoPonto>? minhas,
    List<SugestaoPonto>? fila,
  }) : minhas = minhas ?? [],
       fila = fila ?? [];

  List<SugestaoPonto> minhas;
  List<SugestaoPonto> fila;
  final List<(int, int)> chamadasMinhas = [];
  final List<(int, int)> chamadasFila = [];
  final List<(String, String, String?)> moderacoes = [];
  Completer<void>? pendente;
  SugestoesPontoException? erroLista;
  SugestoesPontoException? erroModeracao;
  final List<NovaSugestaoPonto> criadas = [];
  Object? erroCriar;

  @override
  Future<SugestaoPonto> criar(NovaSugestaoPonto nova) async {
    criadas.add(nova);
    final espera = pendente;
    if (espera != null) await espera.future;
    final erro = erroCriar;
    if (erro != null) throw erro;
    return SugestaoPonto(
      id: 'nova-${criadas.length}',
      nome: nova.nome,
      latitude: nova.latitude,
      longitude: nova.longitude,
      cidade: nova.cidade,
      estado: nova.estado,
      tipo: nova.tipo,
      fotoUrl: nova.fotoUrl,
    );
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarMinhas({
    int pagina = 1,
    int porPagina = 20,
  }) async {
    chamadasMinhas.add((pagina, porPagina));
    return _pagina(minhas, pagina, porPagina);
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarParaModeracao({
    StatusSugestao status = StatusSugestao.pendente,
    int pagina = 1,
    int porPagina = 20,
  }) async {
    chamadasFila.add((pagina, porPagina));
    return _pagina(fila, pagina, porPagina);
  }

  @override
  Future<Ponto> aprovar(String id) async {
    await _moderar('aprovar', id, null);
    return Ponto(
      id: 'p-$id',
      nome: 'Ponto',
      latitude: 0,
      longitude: 0,
      cidade: 'Matão',
      estado: 'SP',
      tipo: TipoPonto.rio,
      criadoPor: 'oficial',
    );
  }

  @override
  Future<SugestaoPonto> rejeitar(String id, {String? motivo}) async {
    await _moderar('rejeitar', id, motivo);
    return sugestaoTeste(id);
  }

  Future<void> _moderar(String acao, String id, String? motivo) async {
    moderacoes.add((acao, id, motivo));
    final espera = pendente;
    if (espera != null) await espera.future;
    final erro = erroModeracao;
    if (erro != null) throw erro;
    fila = fila.where((s) => s.id != id).toList();
  }

  Future<PagedResult<SugestaoPonto>> _pagina(
    List<SugestaoPonto> lista,
    int pagina,
    int porPagina,
  ) async {
    final espera = pendente;
    if (espera != null) await espera.future;
    final erro = erroLista;
    if (erro != null) throw erro;
    final inicio = (pagina - 1) * porPagina;
    final itens = inicio >= lista.length
        ? const <SugestaoPonto>[]
        : lista.sublist(inicio, (inicio + porPagina).clamp(0, lista.length));
    return PagedResult(
      items: itens,
      total: lista.length,
      pagina: pagina,
      porPagina: porPagina,
    );
  }
}
