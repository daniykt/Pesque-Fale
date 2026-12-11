import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/estado_centralizado_rolavel.dart';
import '../domain/sugestao_ponto.dart';
import '../domain/status_sugestao.dart';
import '../providers/minhas_sugestoes_provider.dart';
import 'widgets/botao_sugerir_ponto.dart';
import 'widgets/sugestao_card.dart';

class MinhasSugestoesPage extends StatelessWidget {
  const MinhasSugestoesPage({super.key});

  static const rota = '/pontos/minhas-sugestoes';
  static const _distanciaCarregarMais = 300.0;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MinhasSugestoesProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Minhas sugestões')),
      body: _corpo(context, provider),
    );
  }

  Widget _corpo(BuildContext context, MinhasSugestoesProvider provider) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final itens = provider.itens;

    if (itens.isEmpty) {
      switch (provider.status) {
        case StatusMinhasSugestoes.carregando:
          return const Center(child: CircularProgressIndicator());
        case StatusMinhasSugestoes.erro:
          return EstadoCentralizadoRolavel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off, size: 48, color: colors.danger),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  provider.mensagemErro ??
                      'Não foi possível carregar suas sugestões.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: provider.carregarInicial,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          );
        case StatusMinhasSugestoes.carregado:
          return EstadoCentralizadoRolavel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_location_alt_outlined,
                  size: 56,
                  color: colors.textSecondary,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Você ainda não sugeriu nenhum ponto.',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Conhece um bom lugar para pescar que não está no app? '
                  'Conte para a gente.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                BotaoSugerirPonto(
                  contornado: true,
                  aoVoltar: provider.carregarInicial,
                ),
              ],
            ),
          );
      }
    }

    return RefreshIndicator(
      onRefresh: () => _atualizar(context, provider),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _aoRolar(n, provider),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: itens.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, i) {
            if (i == itens.length) return _Rodape(provider: provider);
            final sugestao = itens[i];
            return SugestaoCard(
              key: ValueKey(sugestao.id),
              sugestao: sugestao,
              onVerPonto: _verPonto(context, sugestao),
            );
          },
        ),
      ),
    );
  }

  Future<void> _atualizar(
    BuildContext context,
    MinhasSugestoesProvider provider,
  ) async {
    await provider.carregarInicial();
    if (provider.status == StatusMinhasSugestoes.erro && context.mounted) {
      AppSnackbar.showError(
        context,
        provider.mensagemErro ?? 'Não foi possível atualizar.',
      );
    }
  }

  VoidCallback? _verPonto(BuildContext context, SugestaoPonto sugestao) {
    final pontoId = sugestao.pontoId;
    if (sugestao.status != StatusSugestao.aprovada || pontoId == null) {
      return null;
    }
    return () => Navigator.of(context).pushNamed('/pontos', arguments: pontoId);
  }

  bool _aoRolar(ScrollNotification n, MinhasSugestoesProvider provider) {
    final metricas = n.metrics;
    if (provider.hasMore &&
        !provider.falhouCarregarMais &&
        metricas.pixels >= metricas.maxScrollExtent - _distanciaCarregarMais) {
      provider.carregarMais();
    }
    return false;
  }
}

class _Rodape extends StatelessWidget {
  const _Rodape({required this.provider});

  final MinhasSugestoesProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.carregandoMais) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (provider.falhouCarregarMais) {
      return Center(
        child: TextButton.icon(
          onPressed: provider.carregarMais,
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.refresh),
          label: const Text('Não carregou. Tentar de novo'),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
