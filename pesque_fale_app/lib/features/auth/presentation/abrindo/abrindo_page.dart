import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../domain/resultado_sessao.dart';
import '../../providers/auth_provider.dart';
import '../widgets/auth_logo.dart';
import '../widgets/auth_primary_button.dart';
import '../widgets/aviso_servidor.dart';

class AbrindoPage extends StatefulWidget {
  const AbrindoPage({super.key});

  @override
  State<AbrindoPage> createState() => _AbrindoPageState();
}

class _AbrindoPageState extends State<AbrindoPage> {
  bool _semConexao = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _restaurar();
    });
  }

  Future<void> _restaurar() async {
    if (_semConexao) setState(() => _semConexao = false);

    final resultado = await context.read<AuthProvider>().restaurarSessao();
    if (!mounted) return;

    final navigator = Navigator.of(context);
    switch (resultado) {
      case SessaoRestaurada(:final authResult):
        navigator.pushReplacementNamed(
          authResult.usuario.onboardingConcluido ? '/entrando' : '/onboarding',
        );
      case SessaoExpirada():
        AppSnackbar.showInfo(context, 'Sua sessão expirou. Entre de novo.');
        navigator.pushReplacementNamed('/login');
      case SessaoAusente():
        navigator.pushReplacementNamed('/cadastro');
      case SessaoSemConexao():
        setState(() => _semConexao = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AuthLogo(
                    alturaSimbolo: 72,
                    alturaNome: 60,
                    espaco: AppSpacing.md,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (_semConexao)
                    _SemConexao(
                      onTentarDeNovo: _restaurar,
                      onOutraConta: () =>
                          Navigator.of(context).pushReplacementNamed('/login'),
                    )
                  else ...[
                    Semantics(
                      label: 'Abrindo o Pesque & Fale',
                      child: CircularProgressIndicator(
                        color: colors.primaryAccent,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const AvisoServidorBanner(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SemConexao extends StatelessWidget {
  const _SemConexao({required this.onTentarDeNovo, required this.onOutraConta});

  final VoidCallback onTentarDeNovo;
  final VoidCallback onOutraConta;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.cloud_off_outlined, size: 48, color: colors.danger),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          liveRegion: true,
          child: Text(
            'Não foi possível conectar ao servidor.',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Verifique sua internet e tente de novo.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        AuthPrimaryButton(label: 'Tentar de novo', onPressed: onTentarDeNovo),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: onOutraConta,
          style: TextButton.styleFrom(
            foregroundColor: colors.primaryAccent,
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('Entrar com outra conta'),
        ),
      ],
    );
  }
}
