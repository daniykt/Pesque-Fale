import '../../clima/data/localizacao_service.dart';
import '../../pesquisa/data/pontos_repository.dart';
import '../../pesquisa/domain/filtros_locais.dart';
import '../../pesquisa/domain/ponto.dart';

class SugestaoPontoService {
  SugestaoPontoService({
    required this.localizacao,
    required this.pontosRepository,
  });

  final LocalizacaoService localizacao;
  final PontosRepository pontosRepository;

  static const raioKm = 5.0;

  bool _jaPediuPermissao = false;

  Future<Ponto?> buscarMaisProximo() async {
    final pedirPermissao = !_jaPediuPermissao;
    _jaPediuPermissao = true;

    try {
      final resultado = await localizacao.obter(pedirPermissao: pedirPermissao);
      if (resultado is! LocalizacaoObtida) return null;

      final pontos = await pontosRepository.buscar(
        filtros: const FiltrosLocais(raioKm: raioKm),
        lat: resultado.latitude,
        lng: resultado.longitude,
        incluirDistancia: true,
      );
      return pontos.isEmpty ? null : pontos.first;
    } catch (_) {
      return null;
    }
  }
}
