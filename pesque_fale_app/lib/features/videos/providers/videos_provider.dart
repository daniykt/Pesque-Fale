import 'package:flutter/foundation.dart';

import '../../feed/domain/publicacao.dart';
import '../../feed/providers/publicacoes_store.dart';
import '../data/videos_exceptions.dart';
import '../data/videos_repository.dart';

class VideosProvider extends ChangeNotifier {
  VideosProvider({
    required this.repository,
    required this.store,
    Publicacao? inicial,
    this.porPagina = 10,
  }) : _inicial = inicial != null && inicial.ehVideo ? inicial : null {
    final primeiro = _inicial;
    if (primeiro != null) _ids.add(primeiro.id);
    store.addListener(_aoMudarStore);
  }

  final Publicacao? _inicial;

  final VideosRepository repository;
  final PublicacoesStore store;
  final int porPagina;

  final List<String> _ids = [];
  int _pagina = 0;
  bool _temMais = true;
  bool _carregando = false;
  String? _erro;
  bool _descartado = false;

  bool get carregando => _carregando;
  bool get temMais => _temMais;
  String? get erro => _erro;

  List<Publicacao> get videos => [
    for (final id in _ids)
      if (store.porId(id) ?? (id == _inicial?.id ? _inicial : null)
          case final p?)
        if (p.ehVideo && !store.foiRemovida(id)) p,
  ];

  Future<void> carregar() async {
    if (_carregando || !_temMais) return;
    _carregando = true;
    _erro = null;
    _notificar();
    try {
      final proxima = _pagina + 1;
      final resultado = await repository.listar(
        pagina: proxima,
        porPagina: porPagina,
      );
      if (_descartado) return;
      _pagina = proxima;
      _temMais =
          resultado.pagina * resultado.porPagina < resultado.total &&
          resultado.items.isNotEmpty;
      store.upsertTodos(resultado.items);
      for (final p in resultado.items) {
        if (!_ids.contains(p.id)) _ids.add(p.id);
      }
    } on VideosException catch (e) {
      if (_descartado) return;
      _erro = e.mensagem;
    } catch (_) {
      if (_descartado) return;
      _erro = 'Não foi possível carregar os vídeos.';
    } finally {
      if (!_descartado) {
        _carregando = false;
        _notificar();
      }
    }
  }

  void carregarMaisSePerto(int indice) {
    if (_erro != null) return;
    if (indice >= videos.length - 3) carregar();
  }

  Future<void> tentarDeNovo() {
    _erro = null;
    return carregar();
  }

  void _aoMudarStore() => _notificar();

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    store.removeListener(_aoMudarStore);
    super.dispose();
  }
}
