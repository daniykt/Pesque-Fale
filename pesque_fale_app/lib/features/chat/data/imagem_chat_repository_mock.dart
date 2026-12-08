import 'dart:typed_data';

import '../domain/mensagem.dart';
import 'imagem_chat_repository.dart';

class ImagemChatRepositoryMock implements ImagemChatRepository {
  static const _delay = Duration(milliseconds: 800);

  @override
  Future<Mensagem> enviar({
    required String outroId,
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    await Future.delayed(_delay);
    final agora = DateTime.now();
    return Mensagem(
      id: 'mock-${agora.microsecondsSinceEpoch}',
      chatId: 'mock_$outroId',
      userId: 'mock',
      nome: 'Você',
      texto: 'Enviou uma foto',
      status: StatusMensagem.enviado,
      criadoEm: agora,
      tipo: TipoMensagem.imagem,
      imagem: const ImagemMensagem(
        url: 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
        largura: 864,
        altura: 576,
      ),
    );
  }
}
