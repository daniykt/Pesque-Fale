import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/feed/data/publicacoes_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a requisição', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = PublicacoesApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'id': 'p1'}), 201),
      ),
    );

    final json = await cliente.criar({'texto': 'Tucunaré'});

    expect(json, {'id': 'p1'});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    expect(sessao.requisicoes.last.method, 'POST');
    expect(sessao.requisicoes.last.body, jsonEncode({'texto': 'Tucunaré'}));
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
