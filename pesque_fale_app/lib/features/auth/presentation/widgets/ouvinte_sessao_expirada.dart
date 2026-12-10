import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../shared/widgets/app_snackbar.dart';
import '../../providers/auth_provider.dart';

class OuvinteSessaoExpirada extends StatefulWidget {
  const OuvinteSessaoExpirada({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  static const mensagem = 'Sua sessão expirou. Entre de novo.';

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<OuvinteSessaoExpirada> createState() => _OuvinteSessaoExpiradaState();
}

class _OuvinteSessaoExpiradaState extends State<OuvinteSessaoExpirada> {
  late final AuthProvider _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _auth.addListener(_verificar);
  }

  void _verificar() {
    if (!_auth.consumirSessaoExpirada()) return;
    widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppSnackbar.showInfo(context, OuvinteSessaoExpirada.mensagem);
      }
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_verificar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
