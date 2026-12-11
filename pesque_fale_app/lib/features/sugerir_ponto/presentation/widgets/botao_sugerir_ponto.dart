import 'package:flutter/material.dart';

class BotaoSugerirPonto extends StatelessWidget {
  const BotaoSugerirPonto({super.key, this.contornado = false});

  static const rota = '/pontos/sugerir';

  final bool contornado;

  @override
  Widget build(BuildContext context) {
    const icone = Icon(Icons.add_location_alt_outlined);
    const texto = Text('Sugerir um ponto');
    const tamanho = Size(48, 48);
    void abrir() => Navigator.of(context).pushNamed(rota);

    if (contornado) {
      return OutlinedButton.icon(
        onPressed: abrir,
        style: OutlinedButton.styleFrom(minimumSize: tamanho),
        icon: icone,
        label: texto,
      );
    }
    return TextButton.icon(
      onPressed: abrir,
      style: TextButton.styleFrom(minimumSize: tamanho),
      icon: icone,
      label: texto,
    );
  }
}
