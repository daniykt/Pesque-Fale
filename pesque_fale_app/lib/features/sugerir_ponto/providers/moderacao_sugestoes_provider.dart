import 'package:flutter/foundation.dart';

import '../data/sugestoes_ponto_exceptions.dart';
import '../data/sugestoes_ponto_repository.dart';
import '../domain/sugestao_ponto.dart';

enum StatusModeracao { carregando, carregado, erro }

class ModeracaoSugestoesProvider extends ChangeNotifier {
  ModeracaoSugestoesProvider({required this.repository, this.porPagina = 20});

  final SugestoesPontoRepository repository;
  final int porPagina;

  StatusModeracao _status = StatusModeracao.carregando;
  final List<SugestaoPonto> _itens = [];
  final Set<String> _moderando = {};
  int _paginaPedida = 0;
  int _total = 0;
  bool _ultimaPaginaIncompleta = false;
  bool _buscando = false;
  bool _carregandoMais = false;
  bool _falhouCarregarMais = false;
  String? _mensagemErro;
  bool _descartado = false;

  StatusModeracao get status => _status;
  List<SugestaoPonto> get itens => List.unmodifiable(_itens);
  int get total => _total;
  bool get carregandoMais => _carregandoMais;
  bool get falhouCarregarMais => _falhouCarregarMais;
  String? get mensagemErro => _mensagemErro;
  bool get hasMore =>
      _status == StatusModeracao.carregado &&
      !_ultimaPaginaIncompleta &&
      _paginaPedida * porPagina < _total;

  bool estaModerando(String id) => _moderando.contains(id);

  Future<void> carregarInicial() async {
    if (_buscando) return;
    _buscando = true;
    _status = StatusModeracao.carregando;
    _mensagemErro = null;
    _falhouCarregarMais = false;
    _notificar();

    try {
      final pagina = await repository.listarParaModeracao(
        pagina: 1,
        porPagina: porPagina,
      );
      _itens
        ..clear()
        ..addAll(pagina.items);
      _paginaPedida = 1;
      _total = pagina.total;
      _ultimaPaginaIncompleta = pagina.items.length < porPagina;
      _status = StatusModeracao.carregado;
    } on SugestoesPontoException catch (e) {
      _mensagemErro = e.message;
      _status = StatusModeracao.erro;
    } finally {
      _buscando = false;
      _notificar();
    }
  }

  Future<void> carregarMais() async {
    if (_buscando || !hasMore) return;
    _buscando = true;
    _carregandoMais = true;
    _falhouCarregarMais = false;
    _notificar();

    try {
      final proxima = _itens.length ~/ porPagina + 1;
      final pagina = await repository.listarParaModeracao(
        pagina: proxima,
        porPagina: porPagina,
      );
      final ids = _itens.map((s) => s.id).toSet();
      _itens.addAll(pagina.items.where((s) => !ids.contains(s.id)));
      _paginaPedida = proxima;
      _total = pagina.total;
      _ultimaPaginaIncompleta = pagina.items.length < porPagina;
    } on SugestoesPontoException {
      _falhouCarregarMais = true;
    } finally {
      _buscando = false;
      _carregandoMais = false;
      _notificar();
    }
  }

  Future<String?> aprovar(String id) {
    return _moderar(id, () => repository.aprovar(id));
  }

  Future<String?> rejeitar(String id, {String? motivo}) {
    return _moderar(id, () => repository.rejeitar(id, motivo: motivo));
  }

  Future<String?> _moderar(String id, Future<Object> Function() acao) async {
    if (!_moderando.add(id)) return 'Aguarde a resposta da ação anterior.';
    _notificar();

    try {
      await acao();
      _remover(id);
      return null;
    } on SugestaoJaModeradaException catch (e) {
      _remover(id);
      return e.message;
    } on SugestaoNaoEncontradaException catch (e) {
      _remover(id);
      return e.message;
    } on SugestoesPontoException catch (e) {
      return e.message;
    } finally {
      _moderando.remove(id);
      _notificar();
    }
  }

  void _remover(String id) {
    final antes = _itens.length;
    _itens.removeWhere((s) => s.id == id);
    if (_itens.length < antes && _total > 0) _total--;
  }

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
