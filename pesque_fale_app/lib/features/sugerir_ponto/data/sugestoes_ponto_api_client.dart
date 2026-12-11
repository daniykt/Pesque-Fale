import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import 'sugestoes_ponto_exceptions.dart';

class SugestoesPontoApiClient {
  SugestoesPontoApiClient({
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

  Future<Map<String, dynamic>> criar(Map<String, dynamic> body) {
    return _request('POST', '/sugestoes-ponto', body: body);
  }

  Future<Map<String, dynamic>> listarMinhas({
    int pagina = 1,
    int porPagina = 20,
  }) {
    return _request(
      'GET',
      '/sugestoes-ponto/minhas',
      queryParams: {'pagina': '$pagina', 'porPagina': '$porPagina'},
      comMeta: true,
    );
  }

  Future<Map<String, dynamic>> listarParaModeracao({
    required String status,
    int pagina = 1,
    int porPagina = 20,
  }) {
    return _request(
      'GET',
      '/sugestoes-ponto',
      queryParams: {
        'status': status,
        'pagina': '$pagina',
        'porPagina': '$porPagina',
      },
      comMeta: true,
    );
  }

  Future<Map<String, dynamic>> aprovar(String id) {
    return _request(
      'POST',
      '/sugestoes-ponto/${Uri.encodeComponent(id)}/aprovar',
    );
  }

  Future<Map<String, dynamic>> rejeitar(String id, {String? motivo}) {
    return _request(
      'POST',
      '/sugestoes-ponto/${Uri.encodeComponent(id)}/rejeitar',
      body: {'motivo': ?motivo},
    );
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    bool comMeta = false,
  }) async {
    final uri = Uri.parse(
      '$baseUrl$path',
    ).replace(queryParameters: queryParams);
    Future<http.Response> tentar(String? token) async {
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);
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
      throw const SugestoesSemConexaoException();
    } on SocketException {
      throw const SugestoesSemConexaoException();
    } on http.ClientException {
      throw const SugestoesSemConexaoException();
    }

    Map<String, dynamic> json;
    try {
      final decodificado = response.body.isEmpty
          ? null
          : jsonDecode(response.body);
      json = decodificado is Map<String, dynamic> ? decodificado : const {};
    } on FormatException {
      json = const {};
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (comMeta) return json;
      return (json['data'] as Map<String, dynamic>?) ?? json;
    }

    throw _mapError(response.statusCode, json);
  }

  SugestoesPontoException _mapError(int statusCode, Map<String, dynamic> json) {
    switch (json['error']?.toString()) {
      case 'TOKEN_INVALIDO':
        return const SugestoesNaoAutenticadoException();
      case 'SEM_PERMISSAO':
        return const SugestoesSemPermissaoException();
      case 'LIMITE_SUGESTOES_PENDENTES':
        return const LimiteSugestoesException();
      case 'SUGESTAO_JA_MODERADA':
        return const SugestaoJaModeradaException();
      case 'SUGESTAO_NAO_ENCONTRADA':
        return const SugestaoNaoEncontradaException();
      case 'VALIDATION_ERROR':
        final details = json['details'];
        final primeiro = details is List && details.isNotEmpty
            ? details.first
            : null;
        final mensagem = primeiro is Map<String, dynamic>
            ? primeiro['mensagem']?.toString()
            : json['message']?.toString();
        return SugestaoValidationException(
          mensagem ?? 'Verifique os campos e tente novamente.',
        );
      default:
        if (statusCode == 401) return const SugestoesNaoAutenticadoException();
        if (statusCode == 403) return const SugestoesSemPermissaoException();
        if (statusCode == 404) return const SugestaoNaoEncontradaException();
        return const SugestoesErroServidorException();
    }
  }
}
