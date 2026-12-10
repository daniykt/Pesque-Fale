import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../auth/data/cliente_autenticado.dart';
import '../../auth/data/token_storage.dart';
import '../../auth/domain/usuario.dart';
import '../domain/perfil_completo.dart';
import '../../feed/domain/publicacao.dart';
import 'perfil_exceptions.dart';

class UsuarioResumido {
  const UsuarioResumido({
    required this.id,
    required this.nome,
    this.username,
    this.fotoPerfil,
    this.souSeguidor,
  });

  final String id;
  final String nome;
  final String? username;
  final String? fotoPerfil;

  /// Se o viewer autenticado segue este usuário. null quando a requisição
  /// foi feita sem autenticação (ex.: tela pública de perfil).
  final bool? souSeguidor;

  factory UsuarioResumido.fromJson(Map<String, dynamic> json) {
    return UsuarioResumido(
      id: json['id']?.toString() ?? '',
      nome: json['nome']?.toString() ?? '',
      username: json['username'] as String?,
      fotoPerfil: json['fotoPerfil'] as String?,
      souSeguidor: json['souSeguidor'] as bool?,
    );
  }

  UsuarioResumido copyWith({bool? souSeguidor}) {
    return UsuarioResumido(
      id: id,
      nome: nome,
      username: username,
      fotoPerfil: fotoPerfil,
      souSeguidor: souSeguidor ?? this.souSeguidor,
    );
  }
}

class ListaPaginada<T> {
  const ListaPaginada({
    required this.itens,
    required this.total,
    required this.pagina,
    required this.porPagina,
  });

  final List<T> itens;
  final int total;
  final int pagina;
  final int porPagina;
}

class PerfilApiClient {
  PerfilApiClient({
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

  Future<PerfilCompleto> buscarPerfil(String id) async {
    final json = await _request('GET', '/usuarios/$id');
    final usuario = Usuario.fromJson(json);
    return PerfilCompleto(
      usuario: usuario,
      isFollowing: json['souSeguidor'] as bool? ?? false,
      seguidoPeloOutro: json['meSegue'] as bool? ?? false,
    );
  }

  Future<void> seguir(String id) async {
    await _request('POST', '/usuarios/$id/seguir');
  }

  Future<void> deixarDeSeguir(String id) async {
    await _request('DELETE', '/usuarios/$id/seguir');
  }

  Future<ListaPaginada<UsuarioResumido>> buscarSeguidores(
    String id, {
    int pagina = 1,
    int porPagina = 20,
  }) async {
    final json = await _requestPaginado(
      'GET',
      '/usuarios/$id/seguidores',
      queryParams: {'pagina': '$pagina', 'porPagina': '$porPagina'},
    );
    final itens = (json['data'] as List<dynamic>? ?? [])
        .map((e) => UsuarioResumido.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = json['meta'] as Map<String, dynamic>? ?? {};
    return ListaPaginada(
      itens: itens,
      total: meta['total'] as int? ?? 0,
      pagina: meta['pagina'] as int? ?? pagina,
      porPagina: meta['porPagina'] as int? ?? porPagina,
    );
  }

  Future<ListaPaginada<UsuarioResumido>> buscarSeguindo(
    String id, {
    int pagina = 1,
    int porPagina = 20,
  }) async {
    final json = await _requestPaginado(
      'GET',
      '/usuarios/$id/seguindo',
      queryParams: {'pagina': '$pagina', 'porPagina': '$porPagina'},
    );
    final itens = (json['data'] as List<dynamic>? ?? [])
        .map((e) => UsuarioResumido.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = json['meta'] as Map<String, dynamic>? ?? {};
    return ListaPaginada(
      itens: itens,
      total: meta['total'] as int? ?? 0,
      pagina: meta['pagina'] as int? ?? pagina,
      porPagina: meta['porPagina'] as int? ?? porPagina,
    );
  }

  Future<ListaPaginada<Publicacao>> buscarPublicacoes(
    String id, {
    int pagina = 1,
    int porPagina = 12,
  }) async {
    final json = await _requestPaginado(
      'GET',
      '/usuarios/$id/publicacoes',
      queryParams: {'pagina': '$pagina', 'porPagina': '$porPagina'},
    );
    final itens = (json['data'] as List<dynamic>? ?? [])
        .map((e) => Publicacao.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = json['meta'] as Map<String, dynamic>? ?? {};
    return ListaPaginada(
      itens: itens,
      total: meta['total'] as int? ?? 0,
      pagina: meta['pagina'] as int? ?? pagina,
      porPagina: meta['porPagina'] as int? ?? porPagina,
    );
  }

  Future<String> atualizarFoto(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) => _upload(
    '/usuarios/me/foto',
    bytes,
    campo: 'foto',
    filename: filename,
    mimeType: mimeType,
  );

  Future<String> atualizarBanner(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) => _upload(
    '/usuarios/me/banner',
    bytes,
    campo: 'banner',
    filename: filename,
    mimeType: mimeType,
  );

  Future<Usuario> editarPerfil(Map<String, dynamic> campos) async {
    final json = await _request('PATCH', '/usuarios/me', body: campos);
    return Usuario.fromJson(json);
  }

  Future<bool> verificarUsername(String username) async {
    final json = await _request('GET', '/usuarios/username/$username');
    return json['disponivel'] as bool? ?? false;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    Future<http.Response> tentar(String? token) async {
      final request = http.Request(method, Uri.parse('$baseUrl$path'))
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
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> _requestPaginado(
    String method,
    String path, {
    Map<String, String>? queryParams,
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
    throw _mapError(response.statusCode, json);
  }

  Future<String> _upload(
    String path,
    Uint8List bytes, {
    required String campo,
    required String filename,
    required String mimeType,
  }) async {
    final tipo = mimeType.split('/');
    Future<http.Response> tentar(String? token) async {
      final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
        ..headers.addAll({if (token != null) 'Authorization': 'Bearer $token'})
        ..files.add(
          http.MultipartFile.fromBytes(
            campo,
            bytes,
            filename: filename,
            contentType: MediaType(tipo[0], tipo[1]),
          ),
        );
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

    final json = _handleResponse(response);
    return json['fotoPerfil']?.toString() ?? json['banner']?.toString() ?? '';
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    Map<String, dynamic> json;
    try {
      json = response.body.isEmpty
          ? const {}
          : jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      json = const {};
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return (json['data'] as Map<String, dynamic>?) ?? json;
    }

    throw _mapError(response.statusCode, json);
  }

  PerfilException _mapError(int statusCode, Map<String, dynamic> json) {
    final code = json['error']?.toString();

    switch (code) {
      case 'USUARIO_NAO_ENCONTRADO':
        return const PerfilNaoEncontradoException();
      case 'ARQUIVO_MUITO_GRANDE':
        return const FotoMuitoGrandeException();
      case 'FORMATO_INVALIDO':
        return const FormatoInvalidoException();
      case 'USERNAME_JA_CADASTRADO':
        return const UsernameJaCadastradoException();
      case 'VALIDATION_ERROR':
        final details = (json['details'] as List<dynamic>?) ?? const [];
        final fieldErrors = <String, String>{};
        for (final d in details) {
          final m = d as Map<String, dynamic>;
          fieldErrors[m['campo']?.toString() ?? 'geral'] =
              m['mensagem']?.toString() ?? '';
        }
        if (fieldErrors.isNotEmpty) {
          return PerfilValidationException(fieldErrors);
        }
        return const FormatoInvalidoException();
      default:
        if (statusCode == 404) return const RecursoNaoDisponivelException();
        return const InternalServerException();
    }
  }
}
