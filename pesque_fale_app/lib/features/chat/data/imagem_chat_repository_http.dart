import 'dart:typed_data';

import '../domain/mensagem.dart';
import 'conversas_api_client.dart';
import 'imagem_chat_repository.dart';

class ImagemChatRepositoryHttp implements ImagemChatRepository {
  ImagemChatRepositoryHttp({required this.apiClient});

  final ConversasApiClient apiClient;

  @override
  Future<Mensagem> enviar({
    required String outroId,
    required Uint8List bytes,
    required String nomeArquivo,
  }) async {
    final json = await apiClient.enviarImagem(
      outroId: outroId,
      bytes: bytes,
      nomeArquivo: nomeArquivo,
    );
    return Mensagem.fromJson(Map<String, dynamic>.from(json['data'] as Map));
  }
}
