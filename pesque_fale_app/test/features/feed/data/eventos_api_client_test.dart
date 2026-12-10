import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/feed/data/eventos_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a requisição', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = EventosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'data': []}), 200),
      ),
    );

    final json = await cliente.listar(futuros: true, porPagina: 10);

    expect(json, {'data': []});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    expect(sessao.requisicoes.last.url.queryParameters, {
      'futuros': 'true',
      'porPagina': '10',
    });
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
