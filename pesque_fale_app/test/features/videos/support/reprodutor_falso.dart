import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pesque_fale_app/features/videos/domain/reprodutor_video.dart';

class ReprodutorFalso implements ReprodutorVideo {
  ReprodutorFalso(this.url);

  final String url;
  final chamadas = <String>[];
  final ValueNotifier<SituacaoReprodutor> _situacao = ValueNotifier(
    SituacaoReprodutor.carregando,
  );
  double? volume;
  bool descartado = false;

  @override
  ValueListenable<SituacaoReprodutor> get situacao => _situacao;

  SituacaoReprodutor get atual => _situacao.value;

  bool get _pronto =>
      _situacao.value != SituacaoReprodutor.carregando &&
      _situacao.value != SituacaoReprodutor.erro;

  int vezes(String chamada) => chamadas.where((c) => c == chamada).length;

  void ficarPronto() => _situacao.value = SituacaoReprodutor.pronto;

  void terminar() => _situacao.value = SituacaoReprodutor.terminou;

  void falhar() => _situacao.value = SituacaoReprodutor.erro;

  @override
  double get proporcao => 9 / 16;

  @override
  Future<void> iniciar() async => chamadas.add('iniciar');

  @override
  Future<void> tocar() async {
    chamadas.add('tocar');
    if (_pronto) _situacao.value = SituacaoReprodutor.tocando;
  }

  @override
  Future<void> pausar() async {
    chamadas.add('pausar');
    if (_situacao.value == SituacaoReprodutor.tocando) {
      _situacao.value = SituacaoReprodutor.pronto;
    }
  }

  @override
  Future<void> recomecar() async {
    chamadas.add('recomecar');
    if (_pronto) _situacao.value = SituacaoReprodutor.tocando;
  }

  @override
  Future<void> definirVolume(double volume) async => this.volume = volume;

  @override
  Widget construirImagem() => SizedBox(key: ValueKey('imagem-$url'));

  @override
  void descartar() => descartado = true;
}

class FabricaReprodutores {
  final criados = <ReprodutorFalso>[];

  ReprodutorFalso criar(String url) {
    final r = ReprodutorFalso(url);
    criados.add(r);
    return r;
  }

  ReprodutorFalso doVideo(String url) => criados.lastWhere((r) => r.url == url);
}
