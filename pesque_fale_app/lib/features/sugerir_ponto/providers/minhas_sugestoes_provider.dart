import 'package:flutter/foundation.dart';

import '../data/sugestoes_ponto_exceptions.dart';
import '../data/sugestoes_ponto_repository.dart';
import '../domain/sugestao_ponto.dart';

enum StatusMinhasSugestoes { carregando, carregado, erro }

class MinhasSugestoesProvider extends ChangeNotifier {
  MinhasSugestoesProvider({required this.repository, this.porPagina = 20});

  final SugestoesPontoRepository repository;
  final int porPagina;

  StatusMinhasSugestoes _status = StatusMinhasSugestoes.carregando;
  final List<SugestaoPonto> _itens = [];
  int _pagina = 0;
  int _total = 0;
  bool _ultimaPaginaIncompleta = false;
  bool _buscando = false;
  bool _carregandoMais = false;
  bool _falhouCarregarMais = false;
  String? _mensagemErro;
  bool _descartado = false;

  StatusMinhasSugestoes get status => _status;
  List<SugestaoPonto> get itens => List.unmodifiable(_itens);
  bool get carregandoMais => _carregandoMais;
  bool get falhouCarregarMais => _falhouCarregarMais;
  String? get mensagemErro => _mensagemErro;
  bool get hasMore =>
      _status == StatusMinhasSugestoes.carregado &&
      !_ultimaPaginaIncompleta &&
      _pagina * porPagina < _total;

  Future<void> carregarInicial() async {
    if (_buscando) return;
    _buscando = true;
    _status = StatusMinhasSugestoes.carregando;
    _mensagemErro = null;
    _falhouCarregarMais = false;
    _notificar();

    try {
      final pagina = await repository.listarMinhas(
        pagina: 1,
        porPagina: porPagina,
      );
      _itens
        ..clear()
        ..addAll(pagina.items);
      _pagina = 1;
      _total = pagina.total;
      _ultimaPaginaIncompleta = pagina.items.length < porPagina;
      _status = StatusMinhasSugestoes.carregado;
    } on SugestoesPontoException catch (e) {
      _mensagemErro = e.message;
      _status = StatusMinhasSugestoes.erro;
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
      final pagina = await repository.listarMinhas(
        pagina: _pagina + 1,
        porPagina: porPagina,
      );
      final ids = _itens.map((s) => s.id).toSet();
      _itens.addAll(pagina.items.where((s) => !ids.contains(s.id)));
      _pagina++;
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

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
