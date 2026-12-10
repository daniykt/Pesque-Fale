import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/feed/data/curtidas_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a requisição', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = CurtidasApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(() => http.Response('', 204)),
    );

    await cliente.curtir('p1');

    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    expect(sessao.requisicoes.last.method, 'POST');
    expect(sessao.requisicoes.last.url.path, '/v1/publicacoes/p1/curtir');
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
