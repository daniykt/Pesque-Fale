import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import 'publicacoes_exceptions.dart';

class CurtidasApiClient {
  CurtidasApiClient({
    required this.baseUrl,
    required this.tokenStorage,
    this.clienteAutenticado,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final TokenStorage tokenStorage;
  final ClienteAutenticado? clienteAutenticado;
  final http.Client _client;

  static const _timeout = Duration(seconds: 30);

  Future<void> curtir(String publicacaoId) =>
      _request('POST', '/publicacoes/$publicacaoId/curtir');

  Future<void> descurtir(String publicacaoId) =>
      _request('DELETE', '/publicacoes/$publicacaoId/curtir');

  Future<void> _request(String method, String path) async {
    Future<http.Response> tentar(String? token) async {
      final request = http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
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
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    Map<String, dynamic> json;
    try {
      json = response.body.isEmpty
          ? const {}
          : jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      json = const {};
    }

    final code = json['error']?.toString();
    if (code == 'PUBLICACAO_NAO_ENCONTRADA') {
      throw const PublicacaoNaoEncontradaException();
    }
    if (response.statusCode == 401) throw const NaoAutenticadoException();
    throw const InternalServerException();
  }
}
