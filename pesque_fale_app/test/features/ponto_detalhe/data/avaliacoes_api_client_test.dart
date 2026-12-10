import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/ponto_detalhe/data/avaliacoes_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a avaliação com o mesmo corpo', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = AvaliacoesApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(
          jsonEncode({
            'data': {'id': 'a1', 'nota': 4},
          }),
          201,
        ),
      ),
    );

    final avaliacao = await cliente.criar('p1', {'nota': 4});

    expect(avaliacao, {'id': 'a1', 'nota': 4});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.method, 'POST');
      expect(r.url.path, '/v1/pontos/p1/avaliacoes');
      expect(jsonDecode(r.body), {'nota': 4});
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
