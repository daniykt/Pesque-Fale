import '../../../core/data/paged_result.dart';
import '../../pesquisa/domain/ponto.dart';
import '../../pesquisa/domain/tipo_ponto.dart';
import '../../pesquisa/domain/usuario_resumo.dart';
import '../domain/nova_sugestao_ponto.dart';
import '../domain/status_sugestao.dart';
import '../domain/sugestao_ponto.dart';
import 'sugestoes_ponto_exceptions.dart';
import 'sugestoes_ponto_repository.dart';

class SugestoesPontoRepositoryMock implements SugestoesPontoRepository {
  SugestoesPontoRepositoryMock({this.delay = const Duration(milliseconds: 400)})
    : _sugestoes = _seed();

  final Duration delay;
  final List<SugestaoPonto> _sugestoes;

  static const limitePendentes = 5;
  static const _contaOficialId = '69397c7f-3249-451c-98b4-6fb7dda07e3e';
  static const _eu = UsuarioResumo(
    id: 'mock-id',
    nome: 'Usuário Mock',
    username: 'usuario_mock',
  );

  static List<SugestaoPonto> _seed() {
    final agora = DateTime.now();
    return [
      SugestaoPonto(
        id: 'sug-1',
        nome: 'Prainha do Rio Mogi',
        descricao: 'Barranco baixo, bom para tilápia no fim da tarde.',
        latitude: -21.6031,
        longitude: -48.3654,
        cidade: 'Matão',
        estado: 'SP',
        tipo: TipoPonto.rio,
        sugeridoPor: _eu,
        criadoEm: agora.subtract(const Duration(hours: 5)),
      ),
      SugestaoPonto(
        id: 'sug-2',
        nome: 'Pesqueiro Recanto Verde',
        latitude: -21.7342,
        longitude: -48.1021,
        cidade: 'Araraquara',
        estado: 'SP',
        tipo: TipoPonto.pesqueiro,
        status: StatusSugestao.aprovada,
        pontoId: '1',
        sugeridoPor: _eu,
        moderadoEm: agora.subtract(const Duration(days: 1)),
        criadoEm: agora.subtract(const Duration(days: 3)),
      ),
      SugestaoPonto(
        id: 'sug-3',
        nome: 'Lagoa do Sítio',
        latitude: -21.5401,
        longitude: -48.4012,
        cidade: 'Dobrada',
        estado: 'SP',
        tipo: TipoPonto.lago,
        status: StatusSugestao.rejeitada,
        motivoRejeicao:
            'Fica em propriedade particular, sem acesso ao público.',
        sugeridoPor: _eu,
        moderadoEm: agora.subtract(const Duration(days: 4)),
        criadoEm: agora.subtract(const Duration(days: 6)),
      ),
      SugestaoPonto(
        id: 'sug-4',
        nome: 'Represa do Broa',
        descricao: 'Tucunaré na beira das pedras.',
        latitude: -22.1867,
        longitude: -47.8986,
        cidade: 'Itirapina',
        estado: 'SP',
        tipo: TipoPonto.represa,
        sugeridoPor: const UsuarioResumo(
          id: 'mock-2',
          nome: 'Bruno Sem Foto',
          username: 'bruno_sf',
        ),
        criadoEm: agora.subtract(const Duration(days: 2)),
      ),
      SugestaoPonto(
        id: 'sug-5',
        nome: 'Pier da Barra',
        latitude: -23.9618,
        longitude: -46.3322,
        cidade: 'Santos',
        estado: 'SP',
        tipo: TipoPonto.mar,
        sugeridoPor: const UsuarioResumo(
          id: 'mock-3',
          nome: 'Carla Vazia',
          username: 'carla_v',
        ),
        criadoEm: agora.subtract(const Duration(days: 1)),
      ),
    ];
  }

  @override
  Future<SugestaoPonto> criar(NovaSugestaoPonto nova) async {
    await Future.delayed(delay);
    final pendentes = _sugestoes.where(
      (s) => s.sugeridoPor?.id == _eu.id && s.status == StatusSugestao.pendente,
    );
    if (pendentes.length >= limitePendentes) {
      throw const LimiteSugestoesException();
    }

    final agora = DateTime.now();
    final sugestao = SugestaoPonto(
      id: 'sug-${agora.microsecondsSinceEpoch}',
      nome: nova.nome.trim(),
      descricao: nova.descricao?.trim(),
      latitude: nova.latitude,
      longitude: nova.longitude,
      cidade: nova.cidade.trim(),
      estado: nova.estado.trim().toUpperCase(),
      tipo: nova.tipo,
      fotoUrl: nova.fotoUrl,
      sugeridoPor: _eu,
      criadoEm: agora,
    );
    _sugestoes.add(sugestao);
    return sugestao;
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarMinhas({
    int pagina = 1,
    int porPagina = 20,
  }) async {
    await Future.delayed(delay);
    final minhas = _sugestoes.where((s) => s.sugeridoPor?.id == _eu.id).toList()
      ..sort((a, b) => b.criadoEm!.compareTo(a.criadoEm!));
    return _pagina(minhas, pagina, porPagina);
  }

  @override
  Future<PagedResult<SugestaoPonto>> listarParaModeracao({
    StatusSugestao status = StatusSugestao.pendente,
    int pagina = 1,
    int porPagina = 20,
  }) async {
    await Future.delayed(delay);
    final lista = _sugestoes.where((s) => s.status == status).toList();
    if (status == StatusSugestao.pendente) {
      lista.sort((a, b) => a.criadoEm!.compareTo(b.criadoEm!));
    } else {
      lista.sort((a, b) => b.moderadoEm!.compareTo(a.moderadoEm!));
    }
    return _pagina(lista, pagina, porPagina);
  }

  @override
  Future<Ponto> aprovar(String id) async {
    await Future.delayed(delay);
    final indice = _indicePendente(id);
    final sugestao = _sugestoes[indice];
    final pontoId = 'ponto-${sugestao.id}';
    _sugestoes[indice] = _moderada(
      sugestao,
      StatusSugestao.aprovada,
      pontoId: pontoId,
    );
    return Ponto(
      id: pontoId,
      nome: sugestao.nome,
      descricao: sugestao.descricao,
      latitude: sugestao.latitude,
      longitude: sugestao.longitude,
      cidade: sugestao.cidade,
      estado: sugestao.estado,
      tipo: sugestao.tipo,
      fotoCapa: sugestao.fotoUrl,
      criadoPor: _contaOficialId,
      criadoEm: DateTime.now().toIso8601String(),
    );
  }

  @override
  Future<SugestaoPonto> rejeitar(String id, {String? motivo}) async {
    await Future.delayed(delay);
    final indice = _indicePendente(id);
    final motivoLimpo = motivo?.trim();
    final rejeitada = _moderada(
      _sugestoes[indice],
      StatusSugestao.rejeitada,
      motivo: motivoLimpo == null || motivoLimpo.isEmpty ? null : motivoLimpo,
    );
    _sugestoes[indice] = rejeitada;
    return rejeitada;
  }

  int _indicePendente(String id) {
    final indice = _sugestoes.indexWhere((s) => s.id == id);
    if (indice == -1) throw const SugestaoNaoEncontradaException();
    if (_sugestoes[indice].status != StatusSugestao.pendente) {
      throw const SugestaoJaModeradaException();
    }
    return indice;
  }

  SugestaoPonto _moderada(
    SugestaoPonto s,
    StatusSugestao status, {
    String? pontoId,
    String? motivo,
  }) {
    return SugestaoPonto(
      id: s.id,
      nome: s.nome,
      descricao: s.descricao,
      latitude: s.latitude,
      longitude: s.longitude,
      cidade: s.cidade,
      estado: s.estado,
      tipo: s.tipo,
      fotoUrl: s.fotoUrl,
      status: status,
      motivoRejeicao: motivo,
      pontoId: pontoId,
      moderadoEm: DateTime.now(),
      criadoEm: s.criadoEm,
      sugeridoPor: s.sugeridoPor,
    );
  }

  PagedResult<SugestaoPonto> _pagina(
    List<SugestaoPonto> lista,
    int pagina,
    int porPagina,
  ) {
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
