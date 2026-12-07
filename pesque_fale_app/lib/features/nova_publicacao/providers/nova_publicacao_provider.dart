import 'package:flutter/foundation.dart';

import '../../auth/providers/auth_provider.dart';
import '../../feed/data/publicacoes_repository.dart';
import '../../feed/data/upload_publicacao_imagem_exceptions.dart';
import '../../feed/data/upload_publicacao_imagem_repository.dart';
import '../../feed/domain/publicacao.dart';
import '../../feed/providers/feed_provider.dart';
import '../../pesquisa/domain/ponto.dart';
import '../data/sugestao_ponto_service.dart';

enum StatusPublicacao { editando, enviando, sucesso, erro }

class NovaPublicacaoProvider extends ChangeNotifier {
  NovaPublicacaoProvider({
    required this.publicacoesRepository,
    required this.uploadRepository,
    required this.feedProvider,
    required this.authProvider,
    this.sugestaoPontoService,
  });

  final PublicacoesRepository publicacoesRepository;
  final UploadPublicacaoImagemRepository uploadRepository;
  final FeedProvider feedProvider;
  final AuthProvider authProvider;
  final SugestaoPontoService? sugestaoPontoService;

  Uint8List? fotoBytes;
  String? fotoFilename;
  String? fotoMimeType;
  Ponto? pontoSelecionado;
  Ponto? pontoSugerido;
  String descricao = '';
  double? avaliacaoNota;
  final Set<String> tagsSelecionadas = {};
  StatusPublicacao status = StatusPublicacao.editando;
  String? mensagemErro;
  bool _descartado = false;

  static const int limiteMaximoTags = 5;
  static const int limiteMaximoDescricao = 300;

  bool get temFotoObrigatoria => fotoBytes != null;
  bool get temLocalObrigatorio => pontoSelecionado != null;
  bool get podePublicar =>
      temFotoObrigatoria &&
      temLocalObrigatorio &&
      status != StatusPublicacao.enviando;
  bool get formularioSujo =>
      fotoBytes != null ||
      pontoSelecionado != null ||
      descricao.isNotEmpty ||
      avaliacaoNota != null ||
      tagsSelecionadas.isNotEmpty;

  /// Define a foto selecionada. Chamar sem argumentos limpa a seleção.
  void setFoto({Uint8List? bytes, String? filename, String? mimeType}) {
    assert(
      (bytes == null) == (filename == null),
      'bytes e filename devem ser informados juntos',
    );
    fotoBytes = bytes;
    fotoFilename = filename;
    fotoMimeType = mimeType;
    notifyListeners();
  }

  void setPonto(Ponto? novoPonto) {
    pontoSelecionado = novoPonto;
    if (novoPonto != null) pontoSugerido = null;
    notifyListeners();
  }

  Future<void> carregarSugestao() async {
    final service = sugestaoPontoService;
    if (service == null) return;
    final ponto = await service.buscarMaisProximo();
    if (_descartado || ponto == null || pontoSelecionado != null) return;
    pontoSugerido = ponto;
    notifyListeners();
  }

  void usarSugestao() {
    final ponto = pontoSugerido;
    if (ponto != null) setPonto(ponto);
  }

  void setDescricao(String novaDescricao) {
    descricao = novaDescricao.substring(
      0,
      novaDescricao.length.clamp(0, limiteMaximoDescricao),
    );
    notifyListeners();
  }

  void setAvaliacao(double? nota) {
    avaliacaoNota = nota;
    notifyListeners();
  }

  void limparAvaliacao() {
    avaliacaoNota = null;
    notifyListeners();
  }

  /// Retorna true se adicionou, false se atingiu o limite ou tag já existe
  bool adicionarTag(String tag) {
    final normalizada = tag.trim();
    if (normalizada.isEmpty) return false;
    if (tagsSelecionadas.length >= limiteMaximoTags) return false;
    if (tagsSelecionadas.contains(normalizada)) return false;
    tagsSelecionadas.add(normalizada);
    notifyListeners();
    return true;
  }

  void removerTag(String tag) {
    if (tagsSelecionadas.remove(tag)) notifyListeners();
  }

  /// Envia a publicação. Retorna a Publicacao criada em caso de sucesso.
  /// Fluxo: upload da imagem → POST /publicacoes → adiciona no FeedProvider.
  Future<Publicacao?> publicar() async {
    if (!podePublicar) return null;
    status = StatusPublicacao.enviando;
    mensagemErro = null;
    notifyListeners();

    try {
      final imagemUrl = await uploadRepository.upload(
        fotoBytes!,
        filename: fotoFilename!,
        mimeType: fotoMimeType ?? 'image/jpeg',
      );

      final criada = await publicacoesRepository.criar(
        descricao: descricao.trim().isEmpty ? null : descricao.trim(),
        imagemUrl: imagemUrl,
        localTexto: pontoSelecionado!.nome,
        avaliacaoNota: avaliacaoNota,
        pontoId: pontoSelecionado!.id,
        tags: tagsSelecionadas.toList(),
      );
      final usuario = authProvider.usuario;
      final publicacao = usuario == null
          ? criada
          : criada.copyWith(
              autorNome: criada.autorNome.isEmpty ? usuario.nome : null,
              autorUsername: criada.autorUsername ?? usuario.username,
              autorFoto: criada.autorFoto ?? usuario.fotoPerfil,
            );

      feedProvider.adicionarPublicacao(publicacao);

      status = StatusPublicacao.sucesso;
      notifyListeners();
      return publicacao;
    } on UploadArquivoMuitoGrandeException {
      mensagemErro = 'A imagem é maior que 5MB. Escolha uma menor.';
      status = StatusPublicacao.erro;
      notifyListeners();
      return null;
    } on UploadFormatoInvalidoException {
      mensagemErro = 'Formato inválido. Use JPG, PNG ou WEBP.';
      status = StatusPublicacao.erro;
      notifyListeners();
      return null;
    } catch (_) {
      mensagemErro = 'Não foi possível publicar. Tente novamente.';
      status = StatusPublicacao.erro;
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
