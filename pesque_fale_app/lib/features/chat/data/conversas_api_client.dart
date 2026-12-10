import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import 'conversas_exceptions.dart';

class ConversasApiClient {
  ConversasApiClient({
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

  Future<Map<String, dynamic>> listar() => _request('GET', '/chats');

  Future<Map<String, dynamic>> listarMutuosSemConversa({
    required int pagina,
    required int porPagina,
  }) => _request(
    'GET',
    '/chats/mutuos-sem-conversa',
    queryParams: {'pagina': '$pagina', 'porPagina': '$porPagina'},
  );

  Future<Map<String, dynamic>> compartilhar({
    required String outroId,
    required String publicacaoId,
  }) => _request(
    'POST',
    '/chats/compartilhar',
    body: {'outroId': outroId, 'publicacaoId': publicacaoId},
  );

  Future<Map<String, dynamic>> enviarImagem({
    required String outroId,
    required Uint8List bytes,
    required String nomeArquivo,
  }) {
    return _enviar(
      (token) =>
          http.MultipartRequest('POST', Uri.parse('$baseUrl/chats/imagem'))
            ..headers.addAll({
              if (token != null) 'Authorization': 'Bearer $token',
            })
            ..fields['outroId'] = outroId
            ..files.add(
              http.MultipartFile.fromBytes(
                'imagem',
                bytes,
                filename: nomeArquivo,
                contentType: _tipoDaImagem(nomeArquivo),
              ),
            ),
    );
  }

  MediaType _tipoDaImagem(String nomeArquivo) =>
      switch (nomeArquivo.split('.').last.toLowerCase()) {
        'png' => MediaType('image', 'png'),
        'webp' => MediaType('image', 'webp'),
        _ => MediaType('image', 'jpeg'),
      };

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
  }) {
    final uri = Uri.parse(
      '$baseUrl$path',
    ).replace(queryParameters: queryParams);
    return _enviar((token) {
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);
      return request;
    });
  }

  Future<Map<String, dynamic>> _enviar(
    http.BaseRequest Function(String? token) montar,
  ) async {
    Future<http.Response> tentar(String? token) async {
      final streamed = await _client.send(montar(token)).timeout(_timeout);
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
    if (statusCode == 413) return const FotoGrandeDemaisException();
    if (statusCode == 415) return const FormatoFotoNaoSuportadoException();
    if (statusCode == 403 && codigo == 'SEM_MUTUAL_FOLLOW') {
      return const SemMutualFollowException();
    }
    if (statusCode == 404 && codigo == 'PUBLICACAO_NAO_ENCONTRADA') {
      return const PublicacaoNaoEncontradaException();
    }
    return const InternalServerException();
  }
}
