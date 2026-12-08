import 'dart:async';
import 'dart:typed_data';

import 'package:pesque_fale_app/features/chat/data/imagem_chat_repository.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';

Mensagem mensagemDeFoto({
  String id = 'm-foto',
  String chatId = 'u1_u2',
  String userId = 'u1',
}) => Mensagem(
  id: id,
  chatId: chatId,
  userId: userId,
  nome: 'Pescador',
  texto: 'Enviou uma foto',
  status: StatusMensagem.enviado,
  criadoEm: DateTime(2026, 12, 7, 10),
  tipo: TipoMensagem.imagem,
  imagem: const ImagemMensagem(
    url: 'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
    largura: 1600,
    altura: 1200,
  ),
);

class FakeImagemChatRepository implements ImagemChatRepository {
  final List<({String outroId, Uint8List bytes, String nomeArquivo})> envios =
      [];
  final List<Completer<Mensagem>> pendentes = [];

  Object? erro;
  Mensagem resposta = mensagemDeFoto();
  bool segurar = false;

  @override
  Future<Mensagem> enviar({
    required String outroId,
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    envios.add((outroId: outroId, bytes: bytes, nomeArquivo: nomeArquivo));
    if (segurar) {
      final completer = Completer<Mensagem>();
      pendentes.add(completer);
      return completer.future;
    }
    final erro = this.erro;
    if (erro != null) throw erro;
    return resposta;
  }
}
