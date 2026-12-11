import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import 'dispositivos_exceptions.dart';

class DispositivosApiClient {
  DispositivosApiClient({
    required this.baseUrl,
    required this.tokenStorage,
    this.clienteAutenticado,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final TokenStorage tokenStorage;
  final ClienteAutenticado? clienteAutenticado;
  final http.Client _client;

  static const _timeout = Duration(seconds: 15);
  static const _caminho = '/usuarios/me/dispositivos';

  Future<void> registrar({required String token, required String plataforma}) =>
      _request('PUT', {'token': token, 'plataforma': plataforma});

  Future<void> remover(String token) => _request('DELETE', {'token': token});

  Future<void> _request(String method, Map<String, String> corpo) async {
    final uri = Uri.parse('$baseUrl$_caminho');
    Future<http.Response> tentar(String? token) async {
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        })
        ..body = jsonEncode(corpo);
      final streamed = await _client.send(request).timeout(_timeout);
      return http.Response.fromStream(streamed);
    }

    http.Response response;
    try {
      final cliente = clienteAutenticado;
      response = cliente == null
          ? await tentar(await tokenStorage.readToken())
          : await cliente.enviar(tentar);
    } on TimeoutException {
      throw const DispositivoPushException(null);
    } on SocketException {
      throw const DispositivoPushException(null);
    } on http.ClientException {
      throw const DispositivoPushException(null);
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw DispositivoPushException(response.statusCode);
  }
}
