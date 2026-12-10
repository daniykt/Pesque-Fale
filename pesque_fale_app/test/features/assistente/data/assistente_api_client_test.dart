import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/assistente/data/assistente_api_client.dart';

import '../../auth/support/sessao_autenticada_falsa.dart';

void main() {
  test('401 renova a sessão e repete a pergunta com o mesmo corpo', () async {
    final sessao = SessaoAutenticadaFalsa();
    final cliente = AssistenteApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: sessao.storage,
      clienteAutenticado: sessao.clienteAutenticado,
      client: sessao.servidor(
        () => http.Response(jsonEncode({'resposta': 'Use minhoca.'}), 200),
      ),
    );

    final json = await cliente.perguntar(
      mensagem: 'Qual isca?',
      historico: const [],
      tela: 'feed',
    );

    expect(json, {'resposta': 'Use minhoca.'});
    expect(sessao.autorizacoes, ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in sessao.requisicoes) {
      expect(r.method, 'POST');
      expect(r.url.path, '/v1/assistente');
      expect(jsonDecode(r.body), {
        'mensagem': 'Qual isca?',
        'historico': [],
        'tela': 'feed',
      });
    }
    expect(sessao.api.refreshEnviados, ['refresh-velho']);
  });
}
