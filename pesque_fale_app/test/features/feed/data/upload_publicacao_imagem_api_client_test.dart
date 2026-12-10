import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/feed/data/upload_publicacao_imagem_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e monta o upload de novo na repetição', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = UploadPublicacaoImagemApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'url': 'https://img/peixe.jpg'}), 201),
      ),
    );

    final json = await cliente.upload(
      Uint8List.fromList([1, 2, 3]),
      filename: 'peixe.jpg',
      mimeType: 'image/jpeg',
    );

    expect(json, {'url': 'https://img/peixe.jpg'});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.url.path, '/v1/publicacoes/imagens');
      expect(r.headers['content-type'], startsWith('multipart/form-data'));
      expect(r.body, contains('name="imagem"; filename="peixe.jpg"'));
      expect(r.body, contains('image/jpeg'));
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
