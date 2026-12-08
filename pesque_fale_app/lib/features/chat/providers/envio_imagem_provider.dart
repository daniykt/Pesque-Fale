import 'package:flutter/foundation.dart';

import '../data/conversas_exceptions.dart';
import '../data/imagem_chat_repository.dart';
import '../domain/mensagem.dart';

enum StatusEnvioImagem { enviando, erro }

class EnvioImagemPendente {
  EnvioImagemPendente({
    required this.id,
    required this.bytes,
    required this.nomeArquivo,
  });

  final int id;
  final Uint8List bytes;
  final String nomeArquivo;
  StatusEnvioImagem status = StatusEnvioImagem.enviando;
  String? mensagemErro;
}

class EnvioImagemProvider extends ChangeNotifier {
  EnvioImagemProvider({
    required this.repository,
    required this.outroId,
    required this.onEnviada,
  });

  final ImagemChatRepository repository;
  final String outroId;
  final ValueChanged<Mensagem> onEnviada;

  final List<EnvioImagemPendente> _pendentes = [];
  int _proximoId = 0;
  bool _descartado = false;

  List<EnvioImagemPendente> get pendentes => List.unmodifiable(_pendentes);

  Future<void> enviar(Uint8List bytes, {required String nomeArquivo}) {
    final pendente = EnvioImagemPendente(
      id: _proximoId++,
      bytes: bytes,
      nomeArquivo: nomeArquivo,
    );
    _pendentes.add(pendente);
    notifyListeners();
    return _tentar(pendente);
  }

  Future<void> tentarDeNovo(EnvioImagemPendente pendente) async {
    if (pendente.status != StatusEnvioImagem.erro ||
        !_pendentes.contains(pendente)) {
      return;
    }
    pendente
      ..status = StatusEnvioImagem.enviando
      ..mensagemErro = null;
    notifyListeners();
    await _tentar(pendente);
  }

  void descartar(EnvioImagemPendente pendente) {
    if (pendente.status != StatusEnvioImagem.erro) return;
    if (_pendentes.remove(pendente)) notifyListeners();
  }

  Future<void> _tentar(EnvioImagemPendente pendente) async {
    try {
      final mensagem = await repository.enviar(
        outroId: outroId,
        bytes: pendente.bytes,
        nomeArquivo: pendente.nomeArquivo,
      );
      if (_descartado) return;
      _pendentes.remove(pendente);
      onEnviada(mensagem);
    } on ConversasException catch (e) {
      if (_descartado) return;
      pendente
        ..status = StatusEnvioImagem.erro
        ..mensagemErro = e.message;
    } catch (_) {
      if (_descartado) return;
      pendente
        ..status = StatusEnvioImagem.erro
        ..mensagemErro = 'Não foi possível enviar a foto.';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}
