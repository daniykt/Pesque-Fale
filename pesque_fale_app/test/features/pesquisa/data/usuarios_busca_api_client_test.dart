import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/pesquisa/data/usuarios_busca_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a busca com o mesmo texto', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = UsuariosBuscaApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'data': []}), 200),
      ),
    );

    final usuarios = await cliente.buscar('danilo');

    expect(usuarios, isEmpty);
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.url.path, '/v1/usuarios');
      expect(r.url.queryParameters, {'busca': 'danilo', 'porPagina': '20'});
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
