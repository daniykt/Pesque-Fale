import 'package:flutter/material.dart';

import '../../../../shared/utils/abrir_link_externo.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../pesquisa/domain/ponto.dart';
import 'como_chegar_sheet.dart';

class BotaoComoChegar extends StatelessWidget {
  const BotaoComoChegar({
    super.key,
    required this.ponto,
    this.abrir = abrirLinkExterno,
  });

  final Ponto ponto;
  final AbridorLink abrir;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const ValueKey('botao-como-chegar'),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: () => _escolherApp(context),
      icon: const Icon(Icons.directions_outlined),
      label: const Text('Como chegar'),
    );
  }

  Future<void> _escolherApp(BuildContext context) async {
    final app = await ComoChegarSheet.show(context);
    if (app == null) return;

    final abriu = await abrir(app.rotaAte(ponto.latitude, ponto.longitude));
    if (abriu || !context.mounted) return;

    AppSnackbar.showError(
      context,
      'Não foi possível abrir o ${app.nome}. '
      'Tente de novo ou use outro aplicativo.',
    );
  }
}
