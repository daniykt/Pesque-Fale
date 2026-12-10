import 'package:flutter/foundation.dart';

import '../data/conversas_exceptions.dart';
import '../data/mutuos_repository.dart';
import '../domain/contato_mutuo.dart';

enum StatusMutuos { carregando, carregado, erro }

class MutuosSemConversaProvider extends ChangeNotifier {
  MutuosSemConversaProvider({required this.repository, this.porPagina = 20});

  final MutuosRepository repository;
  final int porPagina;

  StatusMutuos _status = StatusMutuos.carregando;
  final List<ContatoMutuo> _itens = [];
  int _pagina = 0;
  int _total = 0;
  bool _ultimaPaginaIncompleta = false;
  bool _buscando = false;
  bool _carregandoMais = false;
  bool _falhouCarregarMais = false;
  bool _descartado = false;

  StatusMutuos get status => _status;
  List<ContatoMutuo> get itens => List.unmodifiable(_itens);
  bool get carregandoMais => _carregandoMais;
  bool get falhouCarregarMais => _falhouCarregarMais;
  bool get hasMore =>
      _status == StatusMutuos.carregado &&
      !_ultimaPaginaIncompleta &&
      _pagina * porPagina < _total;

  Future<void> carregarInicial() async {
    if (_buscando) return;
    _buscando = true;
    _status = StatusMutuos.carregando;
    _itens.clear();
    _pagina = 0;
    _total = 0;
    _ultimaPaginaIncompleta = false;
    _falhouCarregarMais = false;
    _notificar();

    try {
      final pagina = await repository.listarSemConversa(
        pagina: 1,
        porPagina: porPagina,
      );
      _itens.addAll(pagina.itens);
      _pagina = 1;
      _total = pagina.total;
      _ultimaPaginaIncompleta = pagina.itens.length < porPagina;
      _status = StatusMutuos.carregado;
    } on ConversasException {
      _status = StatusMutuos.erro;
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
      final pagina = await repository.listarSemConversa(
        pagina: _pagina + 1,
        porPagina: porPagina,
      );
      final ids = _itens.map((c) => c.id).toSet();
      _itens.addAll(pagina.itens.where((c) => !ids.contains(c.id)));
      _pagina++;
      _total = pagina.total;
      _ultimaPaginaIncompleta = pagina.itens.length < porPagina;
    } on ConversasException {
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
