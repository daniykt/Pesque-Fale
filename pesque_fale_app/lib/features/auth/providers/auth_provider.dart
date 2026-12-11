import 'package:flutter/foundation.dart';

import '../data/auth_exceptions.dart';
import '../data/auth_repository.dart';
import '../data/renovador_sessao.dart';
import '../data/sessao_repository.dart';
import '../domain/auth_result.dart';
import '../domain/resultado_sessao.dart';
import '../domain/usuario.dart';

enum AuthStatus { idle, loading, success, error }

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.repository,
    this.sessaoRepository,
    this.renovador,
  }) {
    renovador
      ?..aoRenovar = atualizarToken
      ..aoEncerrar = encerrarSessao;
  }

  final AuthRepository repository;
  final SessaoRepository? sessaoRepository;
  final RenovadorSessao? renovador;

  Future<void> Function()? antesDeSair;

  AuthStatus _status = AuthStatus.idle;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};
  Usuario? _usuario;
  String? _token;
  int _geracaoSessao = 0;
  bool _sessaoExpirou = false;

  int get geracaoSessao => _geracaoSessao;
  bool get sessaoExpirou => _sessaoExpirou;

  AuthStatus get status => _status;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;
  Usuario? get usuario => _usuario;
  bool get estaLogado => _usuario != null;

  /// Cópia em memória do JWT da sessão atual, pra quem precisa dele de forma
  /// síncrona (ex.: handshake do socket). O `TokenStorage` segue sendo a fonte
  /// persistida.
  String? get token => _token;

  Future<void> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async {
    _setLoading();
    try {
      final result = await repository.cadastrar(
        nome: nome,
        email: email,
        senha: senha,
        confirmarSenha: confirmarSenha,
      );
      _setSuccess(result);
    } on ValidationException catch (e) {
      _setValidationError(e);
    } on AuthException catch (e) {
      _setError(e.message);
    }
  }

  Future<void> login({required String email, required String senha}) async {
    _setLoading();
    try {
      final result = await repository.login(email: email, senha: senha);
      _setSuccess(result);
    } on ValidationException catch (e) {
      _setValidationError(e);
    } on AuthException catch (e) {
      _setError(e.message);
    }
  }

  Future<ResultadoSessao> restaurarSessao() async {
    final sessao = sessaoRepository;
    if (sessao == null) return const SessaoAusente();
    final resultado = await sessao.restaurar();
    if (resultado is SessaoRestaurada) _setSuccess(resultado.authResult);
    return resultado;
  }

  Future<void> signOut() async {
    final antesDeSair = this.antesDeSair;
    if (antesDeSair != null) {
      try {
        await antesDeSair();
      } catch (_) {}
    }
    await repository.logout();
    _limparSessao();
    notifyListeners();
  }

  void atualizarToken(String token) {
    if (!estaLogado || token.isEmpty || token == _token) return;
    _token = token;
    notifyListeners();
  }

  void encerrarSessao() {
    if (!estaLogado) return;
    _limparSessao();
    _sessaoExpirou = true;
    notifyListeners();
  }

  bool consumirSessaoExpirada() {
    final expirou = _sessaoExpirou;
    _sessaoExpirou = false;
    return expirou;
  }

  /// Atualiza o usuário compartilhado após uma edição bem-sucedida em
  /// outra tela (ex.: editar perfil), sem precisar de refetch.
  void atualizarUsuario(Usuario novo) {
    _usuario = novo;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    _fieldErrors = const {};
    if (_status == AuthStatus.error) _status = AuthStatus.idle;
    notifyListeners();
  }

  void _setLoading() {
    _status = AuthStatus.loading;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  void _setSuccess(AuthResult result) {
    _usuario = result.usuario;
    _token = result.accessToken;
    _geracaoSessao++;
    _sessaoExpirou = false;
    _status = AuthStatus.success;
    notifyListeners();
  }

  void _limparSessao() {
    _usuario = null;
    _token = null;
    _status = AuthStatus.idle;
    _errorMessage = null;
    _fieldErrors = const {};
  }

  @override
  void dispose() {
    final renovador = this.renovador;
    if (renovador != null) {
      if (renovador.aoRenovar == atualizarToken) renovador.aoRenovar = null;
      if (renovador.aoEncerrar == encerrarSessao) renovador.aoEncerrar = null;
    }
    super.dispose();
  }

  void _setValidationError(ValidationException e) {
    _fieldErrors = e.fieldErrors;
    _errorMessage = e.message;
    _status = AuthStatus.error;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    _status = AuthStatus.error;
    notifyListeners();
  }
}
