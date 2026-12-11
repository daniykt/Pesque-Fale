import 'package:flutter/material.dart';

class BotaoSugerirPonto extends StatelessWidget {
  const BotaoSugerirPonto({super.key, this.contornado = false, this.aoVoltar});

  static const rota = '/pontos/sugerir';

  final bool contornado;
  final VoidCallback? aoVoltar;

  @override
  Widget build(BuildContext context) {
    const icone = Icon(Icons.add_location_alt_outlined);
    const texto = Text('Sugerir um ponto');
    const tamanho = Size(48, 48);
    Future<void> abrir() async {
      final enviada = await Navigator.of(context).pushNamed<Object>(rota);
      if (enviada != null) aoVoltar?.call();
    }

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
