import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../auth/providers/auth_provider.dart';
import '../../feed/data/publicacoes_repository.dart';
import '../../feed/data/upload_publicacao_imagem_exceptions.dart';
import '../../feed/data/upload_publicacao_imagem_repository.dart';
import '../../feed/domain/publicacao.dart';
import '../../feed/providers/feed_provider.dart';
import '../../pesquisa/domain/ponto.dart';
import '../../videos/data/videos_exceptions.dart';
import '../../videos/data/videos_repository.dart';
import '../../videos/domain/assinatura_video.dart';
import '../../videos/domain/video_escolhido.dart';
import '../data/sugestao_ponto_service.dart';

enum StatusPublicacao { editando, enviando, sucesso, erro }

enum TipoMidia { foto, video }

class NovaPublicacaoProvider extends ChangeNotifier {
  NovaPublicacaoProvider({
    required this.publicacoesRepository,
    required this.uploadRepository,
    required this.feedProvider,
    required this.authProvider,
    this.sugestaoPontoService,
    this.videosRepository,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  final PublicacoesRepository publicacoesRepository;
  final UploadPublicacaoImagemRepository uploadRepository;
  final FeedProvider feedProvider;
  final AuthProvider authProvider;
  final SugestaoPontoService? sugestaoPontoService;
  final VideosRepository? videosRepository;
  final DateTime Function() _agora;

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

  TipoMidia tipoMidia = TipoMidia.foto;
  VideoEscolhido? video;
  bool lendoVideo = false;
  double? progressoEnvio;
  bool conferindoVideo = false;
  bool envioCancelado = false;
  AssinaturaVideo? _assinatura;
  String? _videoUrlEnviado;
  Completer<void>? _cancelamento;

  static const int limiteMaximoTags = 5;
  static const int limiteMaximoDescricao = 300;

  bool get temFotoObrigatoria => fotoBytes != null;
  bool get videosDisponiveis => videosRepository != null;
  bool get temMidiaObrigatoria =>
      tipoMidia == TipoMidia.foto ? fotoBytes != null : video != null;
  bool get temLocalObrigatorio => pontoSelecionado != null;
  bool get podePublicar =>
      temMidiaObrigatoria &&
      temLocalObrigatorio &&
      status != StatusPublicacao.enviando;
  bool get podeCancelarEnvio =>
      _cancelamento != null && !conferindoVideo && progressoEnvio != null;
  bool get formularioSujo =>
      fotoBytes != null ||
      video != null ||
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

  void setTipoMidia(TipoMidia tipo) {
    if (tipo == tipoMidia || status == StatusPublicacao.enviando) return;
    if (tipo == TipoMidia.video && !videosDisponiveis) return;
    tipoMidia = tipo;
    if (tipo == TipoMidia.foto) {
      _esquecerVideo();
    } else {
      fotoBytes = null;
      fotoFilename = null;
      fotoMimeType = null;
    }
    _notificar();
  }

  String? setVideo(VideoEscolhido? escolhido) {
    if (status == StatusPublicacao.enviando) return null;
    if (escolhido == null) {
      _esquecerVideo();
      _notificar();
      return null;
    }
    final problema = escolhido.problema;
    if (problema != null) return problema;
    _esquecerVideo();
    video = escolhido;
    _notificar();
    return null;
  }

  Future<String?> escolherVideo(
    Future<VideoEscolhido?> Function() escolher,
  ) async {
    if (lendoVideo || status == StatusPublicacao.enviando) return null;
    lendoVideo = true;
    _notificar();
    try {
      final escolhido = await escolher();
      if (_descartado || escolhido == null) return null;
      return setVideo(escolhido);
    } catch (_) {
      return 'Não foi possível abrir o vídeo. Tente de novo.';
    } finally {
      lendoVideo = false;
      _notificar();
    }
  }

  void cancelarEnvio() {
    final cancelamento = _cancelamento;
    if (cancelamento == null || cancelamento.isCompleted) return;
    cancelamento.complete();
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
    if (tipoMidia == TipoMidia.video) return _publicarVideo();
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
      return _concluir(criada);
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

  Publicacao _concluir(Publicacao criada) {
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
    _notificar();
    return publicacao;
  }

  Future<Publicacao?> _publicarVideo() async {
    final repo = videosRepository;
    final escolhido = video;
    if (repo == null || escolhido == null) return null;

    final cancelamento = Completer<void>();
    _cancelamento = cancelamento;
    status = StatusPublicacao.enviando;
    mensagemErro = null;
    envioCancelado = false;
    conferindoVideo = false;
    progressoEnvio = _videoUrlEnviado == null ? 0 : 1;
    _notificar();

    try {
      final url =
          _videoUrlEnviado ??
          await _enviarVideo(repo, escolhido, cancelamento.future);
      _videoUrlEnviado = url;
      if (_descartado) return null;

      conferindoVideo = true;
      _notificar();
      final criada = await repo.publicar(
        videoUrl: url,
        descricao: descricao.trim().isEmpty ? null : descricao.trim(),
        localTexto: pontoSelecionado!.nome,
        avaliacaoNota: avaliacaoNota,
        pontoId: pontoSelecionado!.id,
        tags: tagsSelecionadas.toList(),
      );
      _assinatura = null;
      _videoUrlEnviado = null;
      if (_descartado) return null;
      return _concluir(criada);
    } on EnvioVideoCanceladoException {
      envioCancelado = true;
      status = StatusPublicacao.editando;
      return null;
    } on VideoRecusadoException catch (e) {
      _assinatura = null;
      _videoUrlEnviado = null;
      return _falhar(e.mensagem);
    } on VideoJaPublicadoException catch (e) {
      _assinatura = null;
      _videoUrlEnviado = null;
      return _falhar(e.mensagem);
    } on VideosException catch (e) {
      return _falhar(e.mensagem);
    } catch (_) {
      return _falhar('Não foi possível publicar. Tente novamente.');
    } finally {
      _cancelamento = null;
      progressoEnvio = null;
      conferindoVideo = false;
      _notificar();
    }
  }

  Future<String> _enviarVideo(
    VideosRepository repo,
    VideoEscolhido escolhido,
    Future<void> cancelamento,
  ) async {
    var assinatura = _assinatura;
    if (assinatura == null || !assinatura.validaEm(_agora())) {
      assinatura = await repo.assinar(tamanho: escolhido.arquivo.tamanho);
      _assinatura = assinatura;
    }
    try {
      return await _enviarCom(repo, escolhido, assinatura, cancelamento);
    } on AssinaturaVideoExpiradaException {
      _assinatura = null;
      final nova = await repo.assinar(tamanho: escolhido.arquivo.tamanho);
      _assinatura = nova;
      progressoEnvio = 0;
      _notificar();
      return _enviarCom(repo, escolhido, nova, cancelamento);
    }
  }

  Future<String> _enviarCom(
    VideosRepository repo,
    VideoEscolhido escolhido,
    AssinaturaVideo assinatura,
    Future<void> cancelamento,
  ) {
    if (_cancelamento?.isCompleted ?? true) {
      throw const EnvioVideoCanceladoException();
    }
    return repo.enviar(
      escolhido.arquivo,
      assinatura,
      aoProgredir: _aoProgredir,
      cancelamento: cancelamento,
    );
  }

  void _aoProgredir(double progresso) {
    final antes = ((progressoEnvio ?? 0) * 100).floor();
    progressoEnvio = progresso;
    if ((progresso * 100).floor() != antes) _notificar();
  }

  Publicacao? _falhar(String mensagem) {
    mensagemErro = mensagem;
    status = StatusPublicacao.erro;
    return null;
  }

  void _esquecerVideo() {
    video = null;
    _assinatura = null;
    _videoUrlEnviado = null;
  }

  void _notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    cancelarEnvio();
    super.dispose();
  }
}
