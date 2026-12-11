import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/confirmacao_sheet.dart';
import '../../../shared/widgets/estado_centralizado_rolavel.dart';
import '../domain/sugestao_ponto.dart';
import '../providers/moderacao_sugestoes_provider.dart';
import 'widgets/moderacao_card.dart';
import 'widgets/rejeitar_sugestao_sheet.dart';

class ModeracaoSugestoesPage extends StatelessWidget {
  const ModeracaoSugestoesPage({super.key});

  static const rota = '/pontos/sugestoes/moderacao';
  static const _distanciaCarregarMais = 300.0;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ModeracaoSugestoesProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Sugestões de pontos')),
      body: _corpo(context, provider),
    );
  }

  Widget _corpo(BuildContext context, ModeracaoSugestoesProvider provider) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final itens = provider.itens;

    if (itens.isEmpty) {
      switch (provider.status) {
        case StatusModeracao.carregando:
          return const Center(child: CircularProgressIndicator());
        case StatusModeracao.erro:
          return EstadoCentralizadoRolavel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: colors.danger),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  provider.mensagemErro ??
                      'Não foi possível carregar as sugestões.',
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
        case StatusModeracao.carregado:
          return RefreshIndicator(
            onRefresh: () => _atualizar(context, provider),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.task_alt,
                            size: 56,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Nenhuma sugestão aguardando análise.',
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
      }
    }

    final total = provider.total;
    return RefreshIndicator(
      onRefresh: () => _atualizar(context, provider),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _aoRolar(n, provider),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: itens.length + 2,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Text(
                total == 1
                    ? '1 sugestão aguardando análise'
                    : '$total sugestões aguardando análise',
                style: textTheme.titleSmall?.copyWith(
                  color: colors.textSecondary,
                ),
              );
            }
            if (i == itens.length + 1) return _Rodape(provider: provider);
            final sugestao = itens[i - 1];
            return ModeracaoCard(
              key: ValueKey(sugestao.id),
              sugestao: sugestao,
              moderando: provider.estaModerando(sugestao.id),
              onAprovar: () => _aprovar(context, provider, sugestao),
              onRejeitar: () => _rejeitar(context, provider, sugestao),
            );
          },
        ),
      ),
    );
  }

  Future<void> _aprovar(
    BuildContext context,
    ModeracaoSugestoesProvider provider,
    SugestaoPonto sugestao,
  ) async {
    final confirmou = await ConfirmacaoSheet.show(
      context,
      titulo: 'Aprovar "${sugestao.nome}"?',
      mensagem: 'O local passa a aparecer para todos na busca e no mapa.',
      confirmar: 'Aprovar',
      iconeConfirmar: Icons.check,
      cancelar: 'Voltar',
      destrutiva: false,
    );
    if (!confirmou) return;
    final erro = await provider.aprovar(sugestao.id);
    if (!context.mounted) return;
    if (erro == null) {
      AppSnackbar.showSuccess(
        context,
        'Sugestão aprovada. O local já aparece na busca.',
      );
    } else {
      AppSnackbar.showError(context, erro);
    }
  }

  Future<void> _rejeitar(
    BuildContext context,
    ModeracaoSugestoesProvider provider,
    SugestaoPonto sugestao,
  ) async {
    final resposta = await RejeitarSugestaoSheet.show(
      context,
      nome: sugestao.nome,
    );
    if (resposta == null) return;
    final erro = await provider.rejeitar(sugestao.id, motivo: resposta.motivo);
    if (!context.mounted) return;
    if (erro == null) {
      AppSnackbar.showSuccess(context, 'Sugestão marcada como não aprovada.');
    } else {
      AppSnackbar.showError(context, erro);
    }
  }

  Future<void> _atualizar(
    BuildContext context,
    ModeracaoSugestoesProvider provider,
  ) async {
    await provider.carregarInicial();
    if (provider.status == StatusModeracao.erro && context.mounted) {
      AppSnackbar.showError(
        context,
        provider.mensagemErro ?? 'Não foi possível atualizar.',
      );
    }
  }

  bool _aoRolar(ScrollNotification n, ModeracaoSugestoesProvider provider) {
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

  final ModeracaoSugestoesProvider provider;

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
