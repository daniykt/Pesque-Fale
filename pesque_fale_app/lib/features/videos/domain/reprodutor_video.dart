import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum SituacaoReprodutor { carregando, pronto, tocando, terminou, erro }

typedef CriarReprodutor = ReprodutorVideo Function(String url);

abstract class ReprodutorVideo {
  ValueListenable<SituacaoReprodutor> get situacao;

  double get proporcao;

  Future<void> iniciar();

  Future<void> tocar();

  Future<void> pausar();

  Future<void> recomecar();

  Future<void> definirVolume(double volume);

  Widget construirImagem();

  void descartar();
}
