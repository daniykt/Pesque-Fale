import 'dart:typed_data';

import '../domain/mensagem.dart';

abstract class ImagemChatRepository {
  Future<Mensagem> enviar({
    required String outroId,
    required Uint8List bytes,
    required String nomeArquivo,
  });
}
