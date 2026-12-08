import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/token_storage.dart';
import 'conversas_exceptions.dart';

class ConversasApiClient {
  ConversasApiClient({
    required this.baseUrl,
    required this.tokenStorage,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final TokenStorage tokenStorage;
  final http.Client _client;

  static const _timeout = Duration(seconds: 30);

  Future<Map<String, dynamic>> listar() => _request('GET', '/chats');

  Future<Map<String, dynamic>> compartilhar({
    required String outroId,
    required String publicacaoId,
  }) => _request(
    'POST',
    '/chats/compartilhar',
    body: {'outroId': outroId, 'publicacaoId': publicacaoId},
  );

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
  }) async {
    final token = await tokenStorage.readToken();
    http.Response response;
    try {
      final uri = Uri.parse(
        '$baseUrl$path',
      ).replace(queryParameters: queryParams);
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);

      final streamed = await _client.send(request).timeout(_timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }

    Map<String, dynamic> json;
    try {
      json = response.body.isEmpty
          ? const {}
          : jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      json = const {};
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json;
    }

    throw _mapError(response.statusCode, json['error']);
  }

  ConversasException _mapError(int statusCode, Object? codigo) {
    if (statusCode == 401) return const NaoAutenticadoException();
    if (statusCode == 403 && codigo == 'SEM_MUTUAL_FOLLOW') {
      return const SemMutualFollowException();
    }
    if (statusCode == 404 && codigo == 'PUBLICACAO_NAO_ENCONTRADA') {
      return const PublicacaoNaoEncontradaException();
    }
    return const InternalServerException();
  }
}
