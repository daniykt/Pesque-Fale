import 'package:flutter/foundation.dart';

import '../../clima/data/localizacao_service.dart';
import '../../feed/data/upload_publicacao_imagem_exceptions.dart';
import '../../feed/data/upload_publicacao_imagem_repository.dart';
import '../../pesquisa/domain/tipo_ponto.dart';
import '../data/sugestoes_ponto_exceptions.dart';
import '../data/sugestoes_ponto_repository.dart';
import '../domain/nova_sugestao_ponto.dart';
import '../domain/sugestao_ponto.dart';

enum StatusSugerirPonto { editando, enviando, sucesso, erro }

class SugerirPontoProvider extends ChangeNotifier {
  SugerirPontoProvider({
    required this.repository,
    required this.uploadRepository,
    required this.localizacao,
  });

  static const limiteNome = 150;
  static const limiteCidade = 100;
  static const limiteDescricao = 1000;
  static const estados = [
    'AC',
    'AL',
    'AP',
    'AM',
    'BA',
    'CE',
    'DF',
    'ES',
    'GO',
    'MA',
    'MT',
    'MS',
    'MG',
    'PA',
    'PB',
    'PR',
    'PE',
    'PI',
    'RJ',
    'RN',
    'RS',
    'RO',
    'RR',
    'SC',
    'SP',
    'SE',
    'TO',
  ];

  final SugestoesPontoRepository repository;
  final UploadPublicacaoImagemRepository uploadRepository;
  final LocalizacaoService localizacao;

  String nome = '';
  TipoPonto? tipo;
  String cidade = '';
  String? estado;
  String descricao = '';
  double? latitude;
  double? longitude;
  Uint8List? fotoBytes;
  String? fotoFilename;
  String? fotoMimeType;
  String? _fotoUrlEnviada;

  StatusSugerirPonto status = StatusSugerirPonto.editando;
  String? mensagemErro;
  Map<String, String> errosPorCampo = const {};
  bool buscandoLocalizacao = false;
  bool _alterado = false;
  bool _descartado = false;

  bool get enviando => status == StatusSugerirPonto.enviando;
  bool get temLocal => latitude != null && longitude != null;
  bool get formularioSujo => _alterado && status != StatusSugerirPonto.sucesso;

  String? erroDe(String campo) => errosPorCampo[campo];

  void setNome(String valor) {
    nome = valor;
    _mudou('nome');
  }

  void setTipo(TipoPonto? valor) {
    tipo = valor;
    _mudou('tipo');
  }

  void setCidade(String valor) {
    cidade = valor;
    _mudou('cidade');
  }

  void setEstado(String? valor) {
    estado = valor;
    _mudou('estado');
  }

  void setDescricao(String valor) {
    descricao = valor.length > limiteDescricao
        ? valor.substring(0, limiteDescricao)
        : valor;
    _mudou('descricao');
  }

  void marcarLocal(double lat, double lng) {
    latitude = lat;
    longitude = lng;
    _mudou('local');
  }

  void setFoto({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) {
    fotoBytes = bytes;
    fotoFilename = filename;
    fotoMimeType = mimeType;
    _fotoUrlEnviada = null;
    _mudou('foto');
  }

  void removerFoto() {
    fotoBytes = null;
    fotoFilename = null;
    fotoMimeType = null;
    _fotoUrlEnviada = null;
    _mudou('foto');
  }

  Future<MotivoSemLocalizacao?> usarMinhaLocalizacao() async {
    if (buscandoLocalizacao) return null;
    buscandoLocalizacao = true;
    _notificar();

    MotivoSemLocalizacao? motivo;
    try {
      final resultado = await localizacao.obter(pedirPermissao: true);
      switch (resultado) {
        case LocalizacaoObtida(:final latitude, :final longitude):
          this.latitude = latitude;
          this.longitude = longitude;
          _alterado = true;
          _limparErro('local');
        case LocalizacaoIndisponivel(motivo: final m):
          motivo = m;
      }
    } catch (_) {
      motivo = MotivoSemLocalizacao.negada;
    } finally {
      buscandoLocalizacao = false;
      _notificar();
    }
    return motivo;
  }

  Map<String, String> validar() {
    final erros = <String, String>{};
    final nomeLimpo = nome.trim();
    if (nomeLimpo.length < 2 || nomeLimpo.length > limiteNome) {
      erros['nome'] = 'O nome precisa ter entre 2 e 150 caracteres.';
    }
    if (tipo == null) {
      erros['tipo'] = 'Escolha o tipo do local.';
    }
    final cidadeLimpa = cidade.trim();
    if (cidadeLimpa.isEmpty || cidadeLimpa.length > limiteCidade) {
      erros['cidade'] = 'Informe a cidade (até 100 caracteres).';
    }
    if (estado == null) {
      erros['estado'] = 'Escolha o estado.';
    }
    if (!temLocal) {
      erros['local'] = 'Marque o local no mapa.';
    }
    return erros;
  }

  Future<SugestaoPonto?> enviar() async {
    if (enviando) return null;

    final erros = validar();
    if (erros.isNotEmpty) {
      errosPorCampo = erros;
      mensagemErro = 'Confira os campos destacados.';
      status = StatusSugerirPonto.erro;
      _notificar();
      return null;
    }

    status = StatusSugerirPonto.enviando;
    mensagemErro = null;
    errosPorCampo = const {};
    _notificar();

    try {
      var fotoUrl = _fotoUrlEnviada;
      final bytes = fotoBytes;
      if (bytes != null && fotoUrl == null) {
        fotoUrl = await uploadRepository.upload(
          bytes,
          filename: fotoFilename ?? 'ponto.jpg',
          mimeType: fotoMimeType ?? 'image/jpeg',
        );
        _fotoUrlEnviada = fotoUrl;
      }

      final sugestao = await repository.criar(
        NovaSugestaoPonto(
          nome: nome,
          descricao: descricao,
          latitude: latitude!,
          longitude: longitude!,
          cidade: cidade,
          estado: estado!,
          tipo: tipo!,
          fotoUrl: fotoUrl,
        ),
      );
      status = StatusSugerirPonto.sucesso;
      _notificar();
      return sugestao;
    } on SugestoesPontoException catch (e) {
      mensagemErro = e.message;
    } on UploadArquivoMuitoGrandeException {
      mensagemErro = 'A imagem é maior que 5MB. Escolha uma menor.';
    } on UploadFormatoInvalidoException {
      mensagemErro = 'Formato inválido. Use JPG, PNG ou WEBP.';
    } on UploadPublicacaoImagemException catch (e) {
      mensagemErro = e.mensagem;
    } catch (_) {
      mensagemErro = 'Não foi possível enviar a sugestão. Tente novamente.';
    }
    status = StatusSugerirPonto.erro;
    _notificar();
    return null;
  }

  void _mudou(String campo) {
    _alterado = true;
    _limparErro(campo);
    _notificar();
  }

  void _limparErro(String campo) {
    if (errosPorCampo.containsKey(campo)) {
      errosPorCampo = Map.of(errosPorCampo)..remove(campo);
    }
  }

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
