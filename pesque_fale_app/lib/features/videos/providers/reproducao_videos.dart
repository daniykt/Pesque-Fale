import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../feed/domain/publicacao.dart';
import '../domain/reprodutor_video.dart';

typedef AgendarDescarte = void Function(VoidCallback descartar);

class ReproducaoVideos extends ChangeNotifier {
  ReproducaoVideos({
    required this.criar,
    this.maxVoltas = 2,
    AgendarDescarte? agendarDescarte,
  }) : _agendarDescarte = agendarDescarte ?? _depoisDoQuadro;

  static const motivoApp = 'app';
  static const motivoRota = 'rota';

  final CriarReprodutor criar;
  final int maxVoltas;
  final AgendarDescarte _agendarDescarte;

  final Map<String, ReprodutorVideo> _reprodutores = {};
  final Map<String, VoidCallback> _ouvintes = {};
  final Map<String, String> _urls = {};
  final Map<String, int> _voltas = {};
  final Set<String> _parados = {};
  final Set<String> _motivosPausa = {};
  String? _atualId;
  bool _comSom = false;
  bool _descartado = false;

  bool get comSom => _comSom;
  String? get atualId => _atualId;
  bool get suspenso => _motivosPausa.isNotEmpty;

  ReprodutorVideo? reprodutor(String id) => _reprodutores[id];

  bool pedeAssistirDeNovo(String id) => _parados.contains(id);

  void focar(List<Publicacao> videos, int indice) {
    if (_descartado || indice < 0 || indice >= videos.length) return;
    final atual = videos[indice];
    final proximo = indice + 1 < videos.length ? videos[indice + 1] : null;
    final manter = {atual.id, ?proximo?.id};

    for (final id in _reprodutores.keys.toList()) {
      if (!manter.contains(id)) _remover(id);
    }

    final anterior = _atualId;
    _atualId = atual.id;
    if (anterior != null && anterior != atual.id) {
      _reprodutores[anterior]?.pausar();
    }

    final jaExistia = _reprodutores.containsKey(atual.id);
    _garantir(atual);
    if (proximo != null) _garantir(proximo);

    if (anterior != atual.id) {
      _voltas[atual.id] = 0;
      _parados.remove(atual.id);
      if (jaExistia && _podeTocar(atual.id)) {
        final r = _reprodutores[atual.id]!;
        r.definirVolume(_volume);
        r.recomecar();
      }
    }
    notifyListeners();
  }

  void alternarSom() {
    if (_descartado) return;
    _comSom = !_comSom;
    final id = _atualId;
    if (id != null) _reprodutores[id]?.definirVolume(_volume);
    notifyListeners();
  }

  void suspender(String motivo) {
    if (_descartado || !_motivosPausa.add(motivo)) return;
    final id = _atualId;
    if (id != null) _reprodutores[id]?.pausar();
    notifyListeners();
  }

  void retomar(String motivo) {
    if (_descartado || !_motivosPausa.remove(motivo)) return;
    final id = _atualId;
    if (id != null && _podeTocar(id)) {
      final r = _reprodutores[id];
      final situacao = r?.situacao.value;
      if (situacao == SituacaoReprodutor.pronto ||
          situacao == SituacaoReprodutor.tocando) {
        r!.definirVolume(_volume);
        r.tocar();
      }
    }
    notifyListeners();
  }

  void assistirDeNovo(String id) {
    if (_descartado || !_parados.remove(id)) return;
    _voltas[id] = 0;
    if (_podeTocar(id)) {
      final r = _reprodutores[id];
      r?.definirVolume(_volume);
      r?.recomecar();
    }
    notifyListeners();
  }

  void tentarDeNovo(String id) {
    final url = _urls[id];
    if (_descartado || url == null) return;
    _remover(id);
    _criar(id, url);
    notifyListeners();
  }

  double get _volume => _comSom ? 1 : 0;

  bool _podeTocar(String id) =>
      id == _atualId && !suspenso && !_parados.contains(id);

  void _garantir(Publicacao p) {
    final url = p.videoUrl;
    if (url == null || url.isEmpty || _reprodutores.containsKey(p.id)) return;
    _criar(p.id, url);
  }

  void _criar(String id, String url) {
    final r = criar(url);
    void ouvinte() => _aoMudar(id, r);
    _reprodutores[id] = r;
    _ouvintes[id] = ouvinte;
    _urls[id] = url;
    r.situacao.addListener(ouvinte);
    r.iniciar();
  }

  void _aoMudar(String id, ReprodutorVideo r) {
    if (_descartado || _reprodutores[id] != r) return;
    switch (r.situacao.value) {
      case SituacaoReprodutor.pronto:
        if (_podeTocar(id)) {
          r.definirVolume(_volume);
          r.tocar();
        }
      case SituacaoReprodutor.terminou:
        if (id != _atualId) return;
        final voltas = (_voltas[id] ?? 0) + 1;
        _voltas[id] = voltas;
        if (voltas < maxVoltas) {
          if (_podeTocar(id)) r.recomecar();
        } else {
          _parados.add(id);
          notifyListeners();
        }
      case SituacaoReprodutor.carregando:
      case SituacaoReprodutor.tocando:
      case SituacaoReprodutor.erro:
        break;
    }
  }

  void _remover(String id) {
    final r = _reprodutores.remove(id);
    final ouvinte = _ouvintes.remove(id);
    _voltas.remove(id);
    _parados.remove(id);
    if (r == null) return;
    if (ouvinte != null) r.situacao.removeListener(ouvinte);
    r.pausar();
    _agendarDescarte(r.descartar);
  }

  static void _depoisDoQuadro(VoidCallback descartar) {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => descartar())
      ..scheduleFrame();
  }

  @override
  void dispose() {
    for (final id in _reprodutores.keys.toList()) {
      _remover(id);
    }
    _descartado = true;
    super.dispose();
  }
}
