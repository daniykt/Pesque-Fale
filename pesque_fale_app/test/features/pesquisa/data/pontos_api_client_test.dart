import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/pesquisa/data/pontos_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a busca com os mesmos filtros', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = PontosApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'data': []}), 200),
      ),
    );

    final pontos = await cliente.buscar({'tipo': 'rio', 'raio': '50'});

    expect(pontos, isEmpty);
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.method, 'GET');
      expect(r.url.path, '/v1/pontos');
      expect(r.url.queryParameters, {'tipo': 'rio', 'raio': '50'});
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
