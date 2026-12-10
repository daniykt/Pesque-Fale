import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/notificacoes/data/notificacoes_api_client.dart';

import '../../auth/support/api_refresh_falsa.dart';
import '../../auth/support/fake_token_storage.dart';

void main() {
  test('401 renova a sessão e repete a requisição', () async {
    final api = ApiRefreshFalsa();
    final storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
    final requisicoes = <http.Request>[];
    final cliente = NotificacoesApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: storage,
      clienteAutenticado: ClienteAutenticado(
        renovador: RenovadorSessao(
          apiClient: api.apiClient,
          tokenStorage: storage,
        ),
      ),
      client: MockClient((request) async {
        requisicoes.add(request);
        if (request.headers['Authorization'] != 'Bearer acesso-novo') {
          return http.Response(jsonEncode({'error': 'TOKEN_INVALIDO'}), 401);
        }
        return http.Response(jsonEncode({'data': 3}), 200);
      }),
    );

    final json = await cliente.contarNaoLidas();

    expect(json, {'data': 3});
    expect(
      [for (final r in requisicoes) r.headers['Authorization']],
      ['Bearer acesso-velho', 'Bearer acesso-novo'],
    );
    expect(requisicoes.last.url.path, '/v1/notificacoes/nao-lidas');
    expect(api.refreshEnviados, ['refresh-velho']);
  });
}
