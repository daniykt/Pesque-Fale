import 'package:http/http.dart' as http;

import 'renovador_sessao.dart';

typedef RequisicaoAutenticada = Future<http.Response> Function(String? token);

class ClienteAutenticado {
  ClienteAutenticado({required this.renovador});

  final RenovadorSessao renovador;

  Future<http.Response> enviar(RequisicaoAutenticada requisicao) async {
    final token = await renovador.tokenValido();
    final resposta = await requisicao(token);
    if (resposta.statusCode != 401 || token == null) return resposta;

    final String novoToken;
    try {
      novoToken = await renovador.renovar(tokenRejeitado: token);
    } catch (_) {
      return resposta;
    }
    return requisicao(novoToken);
  }
}
