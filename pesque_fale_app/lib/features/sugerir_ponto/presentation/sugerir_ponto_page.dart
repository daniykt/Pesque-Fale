import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/confirmacao_sheet.dart';
import '../../clima/data/localizacao_service.dart';
import '../../nova_publicacao/presentation/widgets/campo_descricao.dart';
import '../../nova_publicacao/presentation/widgets/campo_foto.dart';
import '../../pesquisa/domain/tipo_ponto.dart';
import '../domain/sugestao_ponto.dart';
import '../providers/sugerir_ponto_provider.dart';
import 'widgets/campo_local_mapa.dart';

class SugerirPontoPage extends StatelessWidget {
  const SugerirPontoPage({super.key});

  static const mensagemEnviada =
      'Sugestão enviada. Você acompanha em Minhas sugestões.';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SugerirPontoProvider>();
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: !provider.enviando && !provider.formularioSujo,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || provider.enviando) return;
        final descartar = await _confirmarDescartar(context);
        if (descartar && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Sugerir um ponto')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Conhece um bom lugar para pescar? Envie os dados. '
                'A equipe analisa antes de o local aparecer para todos.',
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _Rotulo(texto: 'Nome do local', obrigatorio: true),
              TextFormField(
                key: const ValueKey('campo-nome'),
                initialValue: provider.nome,
                onChanged: provider.setNome,
                maxLength: SugerirPontoProvider.limiteNome,
                textCapitalization: TextCapitalization.words,
                decoration: _decoracao(
                  dica: 'Ex.: Pesqueiro do Zé',
                  erro: provider.erroDe('nome'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const _Rotulo(texto: 'Tipo', obrigatorio: true),
              DropdownButtonFormField<TipoPonto>(
                key: const ValueKey('campo-tipo'),
                initialValue: provider.tipo,
                isExpanded: true,
                items: [
                  for (final tipo in TipoPonto.values)
                    DropdownMenuItem(value: tipo, child: Text(tipo.label)),
                ],
                onChanged: provider.enviando ? null : provider.setTipo,
                decoration: _decoracao(
                  dica: 'Escolha o tipo',
                  erro: provider.erroDe('tipo'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _Rotulo(texto: 'Cidade', obrigatorio: true),
              TextFormField(
                key: const ValueKey('campo-cidade'),
                initialValue: provider.cidade,
                onChanged: provider.setCidade,
                maxLength: SugerirPontoProvider.limiteCidade,
                textCapitalization: TextCapitalization.words,
                decoration: _decoracao(
                  dica: 'Ex.: Matão',
                  erro: provider.erroDe('cidade'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const _Rotulo(texto: 'Estado', obrigatorio: true),
              DropdownButtonFormField<String>(
                key: const ValueKey('campo-estado'),
                initialValue: provider.estado,
                isExpanded: true,
                menuMaxHeight: 320,
                items: [
                  for (final uf in SugerirPontoProvider.estados)
                    DropdownMenuItem(value: uf, child: Text(uf)),
                ],
                onChanged: provider.enviando ? null : provider.setEstado,
                decoration: _decoracao(
                  dica: 'Escolha o estado',
                  erro: provider.erroDe('estado'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _Rotulo(texto: 'Onde fica', obrigatorio: true),
              CampoLocalMapa(
                latitude: provider.latitude,
                longitude: provider.longitude,
                buscandoLocalizacao: provider.buscandoLocalizacao,
                erro: provider.erroDe('local'),
                onMarcar: provider.marcarLocal,
                onUsarMinhaLocalizacao: () =>
                    _usarMinhaLocalizacao(context, provider),
              ),
              const SizedBox(height: AppSpacing.lg),
              CampoDescricao(
                valor: provider.descricao,
                onChanged: provider.setDescricao,
                limite: SugerirPontoProvider.limiteDescricao,
                dica: 'Como chegar, o que se pesca, estrutura do local...',
              ),
              const SizedBox(height: AppSpacing.md),
              const _Rotulo(texto: 'Foto (opcional)'),
              CampoFoto(
                foto: provider.fotoBytes,
                onEscolher: () => _escolherFoto(provider),
                onRemover: provider.removerFoto,
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: provider.enviando
                      ? null
                      : () => _enviar(context, provider),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.mdRadius,
                    ),
                  ),
                  child: provider.enviando
                      ? const _Enviando()
                      : const Text(
                          'Enviar sugestão',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _decoracao({required String dica, String? erro}) {
    return InputDecoration(
      hintText: dica,
      errorText: erro,
      errorMaxLines: 2,
      border: OutlineInputBorder(borderRadius: AppRadius.mdRadius),
    );
  }

  Future<void> _usarMinhaLocalizacao(
    BuildContext context,
    SugerirPontoProvider provider,
  ) async {
    final motivo = await provider.usarMinhaLocalizacao();
    if (motivo == null || !context.mounted) return;
    switch (motivo) {
      case MotivoSemLocalizacao.servicoDesligado:
        AppSnackbar.showWarning(
          context,
          'A localização do aparelho está desligada.',
          acaoLabel: 'Ativar',
          onAcao: () => provider.localizacao.abrirConfiguracoes(motivo),
        );
      case MotivoSemLocalizacao.negadaParaSempre:
        AppSnackbar.showWarning(
          context,
          'O app não tem permissão de localização.',
          acaoLabel: 'Abrir ajustes',
          onAcao: () => provider.localizacao.abrirConfiguracoes(motivo),
        );
      case MotivoSemLocalizacao.negada:
        AppSnackbar.showWarning(
          context,
          'Não foi possível pegar sua localização. Marque o local no mapa.',
        );
    }
  }

  Future<void> _escolherFoto(SugerirPontoProvider provider) async {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (arquivo == null) return;
    final bytes = await arquivo.readAsBytes();
    provider.setFoto(
      bytes: bytes,
      filename: arquivo.name,
      mimeType: arquivo.mimeType ?? 'image/jpeg',
    );
  }

  Future<void> _enviar(
    BuildContext context,
    SugerirPontoProvider provider,
  ) async {
    final SugestaoPonto? sugestao = await provider.enviar();
    if (!context.mounted) return;
    if (sugestao != null) {
      Navigator.of(context).pop(sugestao);
      AppSnackbar.showSuccess(context, mensagemEnviada);
    } else if (provider.mensagemErro != null) {
      AppSnackbar.showError(context, provider.mensagemErro!);
    }
  }

  Future<bool> _confirmarDescartar(BuildContext context) {
    return ConfirmacaoSheet.show(
      context,
      titulo: 'Descartar a sugestão?',
      mensagem: 'As informações preenchidas serão perdidas.',
      confirmar: 'Descartar',
      iconeConfirmar: Icons.delete_outline,
      cancelar: 'Continuar editando',
    );
  }
}

class _Enviando extends StatelessWidget {
  const _Enviando();

  @override
  Widget build(BuildContext context) {
    final cor = IconTheme.of(context).color;
    return Semantics(
      label: 'Enviando a sugestão',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: cor),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Text('Enviando...'),
        ],
      ),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo({required this.texto, this.obrigatorio = false});

  final String texto;
  final bool obrigatorio;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text.rich(
        TextSpan(
          text: texto,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
          children: [
            if (obrigatorio)
              TextSpan(
                text: ' *',
                style: TextStyle(color: colors.danger),
              ),
          ],
        ),
      ),
    );
  }
}
