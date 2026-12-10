import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';

import 'api_refresh_falsa.dart';
import 'fake_token_storage.dart';

class SessaoAutenticadaFalsa {
  final api = ApiRefreshFalsa();
  final storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
  final requisicoes = <http.Request>[];

  late final clienteAutenticado = ClienteAutenticado(
    renovador: RenovadorSessao(apiClient: api.apiClient, tokenStorage: storage),
  );

  http.Client servidor(http.Response Function() resposta) {
    return MockClient((request) async {
      requisicoes.add(request);
      if (request.headers['Authorization'] != 'Bearer acesso-novo') {
        return http.Response(jsonEncode({'error': 'TOKEN_INVALIDO'}), 401);
      }
      return resposta();
    });
  }

  List<String?> get autorizacoes => [
    for (final r in requisicoes) r.headers['Authorization'],
  ];
}
