import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/auth_result.dart';
import '../domain/tokens_sessao.dart';
import '../domain/usuario.dart';
import 'auth_exceptions.dart';

class AuthApiClient {
  AuthApiClient({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  static const _timeout = Duration(seconds: 10);
  static const _timeoutSessao = Duration(seconds: 60);

  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) {
    return _post('/auth/cadastro', {
      'nome': nome,
      'email': email,
      'senha': senha,
      'confirmarSenha': confirmarSenha,
    });
  }

  Future<AuthResult> login({required String email, required String senha}) {
    return _post('/auth/login', {'email': email, 'senha': senha});
  }

  Future<Usuario> buscarMe(String token) async {
    final response = await _enviar(
      _client.get(
        Uri.parse('$baseUrl/usuarios/me'),
        headers: {'Authorization': 'Bearer $token'},
      ),
      _timeoutSessao,
    );

    if (response.statusCode == 401 || response.statusCode == 404) {
      throw const SessaoInvalidaException();
    }
    if (response.statusCode != 200) throw const InternalServerException();

    final Object? json;
    try {
      json = jsonDecode(response.body);
    } on FormatException {
      throw const InternalServerException();
    }
    final data = json is Map<String, dynamic> ? json['data'] : null;
    if (data is! Map<String, dynamic>) throw const InternalServerException();
    return Usuario.fromJson(data);
  }

  Future<TokensSessao> renovar(String refreshToken) async {
    final response = await _enviar(
      _client.post(
        Uri.parse('$baseUrl/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ),
      _timeoutSessao,
    );

    if (response.statusCode == 400 || response.statusCode == 401) {
      throw const SessaoInvalidaException();
    }
    if (response.statusCode != 200) throw const InternalServerException();

    final Object? json;
    try {
      json = jsonDecode(response.body);
    } on FormatException {
      throw const InternalServerException();
    }
    final data = json is Map<String, dynamic> ? json['data'] : null;
    final accessToken = data is Map<String, dynamic>
        ? data['access_token']
        : null;
    final novoRefreshToken = data is Map<String, dynamic>
        ? data['refresh_token']
        : null;
    if (accessToken is! String ||
        accessToken.isEmpty ||
        novoRefreshToken is! String ||
        novoRefreshToken.isEmpty) {
      throw const InternalServerException();
    }
    return TokensSessao(
      accessToken: accessToken,
      refreshToken: novoRefreshToken,
    );
  }

  Future<void> logout(String refreshToken) async {
    final response = await _enviar(
      _client.post(
        Uri.parse('$baseUrl/auth/logout'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ),
      _timeout,
    );

    if (response.statusCode != 204 && response.statusCode != 200) {
      throw const InternalServerException();
    }
  }

  Future<http.Response> _enviar(
    Future<http.Response> requisicao,
    Duration timeout,
  ) async {
    try {
      return await requisicao.timeout(timeout);
    } on TimeoutException {
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }
  }

  Future<AuthResult> _post(String path, Map<String, dynamic> body) async {
    final response = await _enviar(
      _client.post(
        Uri.parse('$baseUrl$path'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ),
      _timeout,
    );

    final Map<String, dynamic> json = response.body.isEmpty
        ? const {}
        : jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200 || response.statusCode == 201) {
      return AuthResult.fromJson(
        (json['data'] as Map<String, dynamic>?) ?? const {},
      );
    }

    throw _mapError(response.statusCode, json);
  }

  AuthException _mapError(int statusCode, Map<String, dynamic> json) {
    final code = json['error']?.toString();

    switch (code) {
      case 'VALIDATION_ERROR':
        final details = (json['details'] as List<dynamic>?) ?? const [];
        final fieldErrors = <String, String>{};
        for (final d in details) {
          final m = d as Map<String, dynamic>;
          fieldErrors[m['campo']?.toString() ?? 'geral'] =
              m['mensagem']?.toString() ?? '';
        }
        return ValidationException(fieldErrors);
      case 'EMAIL_JA_CADASTRADO':
        return const EmailJaCadastradoException();
      case 'CREDENCIAIS_INVALIDAS':
        return const CredenciaisInvalidasException();
      default:
        return const InternalServerException();
    }
  }
}
