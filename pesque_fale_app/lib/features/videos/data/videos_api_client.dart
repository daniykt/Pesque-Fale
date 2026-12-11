import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import 'videos_exceptions.dart';

class VideosApiClient {
  VideosApiClient({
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
  static const _timeoutConferencia = Duration(seconds: 60);

  Future<Map<String, dynamic>> assinar({required int tamanho}) => _request(
    'POST',
    '/publicacoes/videos/assinatura',
    body: {'tamanho': tamanho},
  );

  Future<Map<String, dynamic>> publicar(Map<String, dynamic> body) => _request(
    'POST',
    '/publicacoes',
    body: body,
    timeout: _timeoutConferencia,
  );

  Future<Map<String, dynamic>> listar({
    required int pagina,
    required int porPagina,
  }) => _request(
    'GET',
    '/publicacoes',
    queryParams: {
      'tipo': 'video',
      'pagina': '$pagina',
      'porPagina': '$porPagina',
    },
  );

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? queryParams,
    Map<String, dynamic>? body,
    Duration timeout = _timeout,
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
      final streamed = await _client.send(request).timeout(timeout);
      return http.Response.fromStream(streamed);
    }

    http.Response response;
    try {
      final cliente = clienteAutenticado;
      response = cliente == null
          ? await tentar(await tokenStorage.readToken())
          : await cliente.enviar(tentar);
    } on TimeoutException {
      throw const SemConexaoVideosException();
    } on SocketException {
      throw const SemConexaoVideosException();
    } on http.ClientException {
      throw const SemConexaoVideosException();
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
      return json;
    }

    throw _mapError(response.statusCode, json);
  }

  VideosException _mapError(int statusCode, Map<String, dynamic> json) {
    final code = json['error']?.toString();
    switch (code) {
      case 'LIMITE_VIDEOS_DIARIO':
        return LimiteVideosException(
          _mensagem(
            json,
            'Você já publicou 3 vídeos hoje. Tente de novo amanhã.',
          ),
        );
      case 'LIMITE_VIDEOS_MENSAL':
        return LimiteVideosException(
          _mensagem(
            json,
            'Os vídeos estão temporariamente indisponíveis. '
            'Tente de novo mais tarde.',
          ),
        );
      case 'VIDEOS_INDISPONIVEIS':
      case 'VIDEO_NAO_CONFERIDO':
        return VideosIndisponiveisException(
          _mensagem(json, 'Os vídeos ainda não estão disponíveis.'),
        );
      case 'VIDEO_JA_PUBLICADO':
        return const VideoJaPublicadoException();
      case 'VIDEO_MUITO_GRANDE':
      case 'VIDEO_MUITO_LONGO':
      case 'VIDEO_INVALIDO':
      case 'VALIDATION_ERROR':
      case 'FORBIDDEN':
        return VideoRecusadoException(
          _mensagem(json, 'Não foi possível publicar este vídeo.'),
        );
      default:
        if (statusCode == 401) {
          return const VideosException('Faça login para publicar vídeos.');
        }
        return const VideosException('Erro no servidor. Tente novamente.');
    }
  }

  String _mensagem(Map<String, dynamic> json, String padrao) {
    final details = json['details'];
    if (details is List && details.isNotEmpty) {
      final primeiro = details.first;
      if (primeiro is Map && primeiro['message'] is String) {
        return primeiro['message'] as String;
      }
    }
    final message = json['message'];
    return message is String && message.isNotEmpty ? message : padrao;
  }
}
