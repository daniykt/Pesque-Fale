import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/auth_api_client.dart';

class ApiRefreshFalsa {
  final List<String> refreshEnviados = [];
  final List<Completer<http.Response>> pendentes = [];
  bool segurar = false;
  http.Response Function(String refreshToken) responder = (refreshToken) =>
      ApiRefreshFalsa.par('acesso-novo', 'refresh-novo');

  late final AuthApiClient apiClient = AuthApiClient(
    baseUrl: 'https://api.teste/v1',
    client: MockClient((request) async {
      final corpo = jsonDecode(request.body) as Map<String, dynamic>;
      final refreshToken = corpo['refresh_token'] as String;
      refreshEnviados.add(refreshToken);
      if (!segurar) return responder(refreshToken);
      final pendente = Completer<http.Response>();
      pendentes.add(pendente);
      return pendente.future;
    }),
  );

  void liberar() {
    for (final pendente in pendentes) {
      pendente.complete(responder(refreshEnviados.last));
    }
    pendentes.clear();
  }

  static http.Response par(String accessToken, String refreshToken) =>
      http.Response(
        jsonEncode({
          'data': {'access_token': accessToken, 'refresh_token': refreshToken},
        }),
        200,
      );

  static http.Response recusado() => http.Response(
    jsonEncode({
      'error': 'REFRESH_TOKEN_INVALIDO',
      'message': 'Sua sessão expirou. Entre de novo.',
    }),
    401,
  );

  static http.Response erroServidor() =>
      http.Response(jsonEncode({'error': 'INTERNAL_ERROR'}), 500);
}
