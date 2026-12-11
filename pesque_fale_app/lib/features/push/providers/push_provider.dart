import 'dart:async';

import '../../auth/providers/auth_provider.dart';
import '../data/dispositivos_repository.dart';
import '../data/permissao_push_storage.dart';
import '../data/push_service.dart';
import '../domain/destino_push.dart';

class PushProvider {
  PushProvider({
    required this.service,
    required this.repository,
    required this.authProvider,
    PermissaoPushStorage? permissaoStorage,
    this.tempoMaximoRemocao = const Duration(seconds: 5),
  }) : permissaoStorage = permissaoStorage ?? PermissaoPushStorage() {
    authProvider
      ..antesDeSair = removerDispositivo
      ..addListener(_reagirAuth);
  }

  final PushService service;
  final DispositivosRepository repository;
  final AuthProvider authProvider;
  final PermissaoPushStorage permissaoStorage;
  final Duration tempoMaximoRemocao;

  int? _geracaoAtiva;
  String? _token;
  StreamSubscription<String>? _assinatura;
  StreamSubscription<Map<String, String>>? _assinaturaToques;
  bool _leuToqueInicial = false;
  DestinoPush? _destinoPendente;
  void Function(DestinoPush destino)? _abrirDestino;
  bool _descartado = false;

  void prepararNavegacao(void Function(DestinoPush destino) abrir) {
    _abrirDestino = abrir;
    _abrirPendente();
  }

  void soltarNavegacao(void Function(DestinoPush destino) abrir) {
    if (_abrirDestino == abrir) _abrirDestino = null;
  }

  Future<void> aoEntrarNaHome() async {
    if (_descartado || !authProvider.estaLogado) return;
    final geracao = authProvider.geracaoSessao;
    if (_geracaoAtiva == geracao) {
      _abrirPendente();
      return;
    }
    _geracaoAtiva = geracao;

    if (!await service.iniciar() || !_sessaoAtual(geracao)) return;
    _assinaturaToques ??= service.toques.listen(_guardarToque);
    if (!_leuToqueInicial) {
      _leuToqueInicial = true;
      final dados = await service.toqueInicial();
      if (dados != null) _guardarToque(dados);
    }
    _abrirPendente();

    final bool permitido;
    if (await permissaoStorage.jaPediu()) {
      permitido = await service.permitido();
    } else {
      await permissaoStorage.marcarComoPedida();
      permitido = await service.pedirPermissao();
    }
    if (!permitido || !_sessaoAtual(geracao)) return;

    await _assinatura?.cancel();
    _assinatura = service.tokenRenovado.listen((token) {
      if (_sessaoAtual(geracao)) _registrar(token);
    });
    final token = await service.obterToken();
    if (token != null && _sessaoAtual(geracao)) await _registrar(token);
  }

  Future<void> removerDispositivo() async {
    final token = _token;
    _desativar();
    if (token != null) {
      try {
        await repository.remover(token).timeout(tempoMaximoRemocao);
      } catch (_) {}
    }
    _apagarToken();
  }

  void dispose() {
    _descartado = true;
    _desativar();
    _assinaturaToques?.cancel();
    _assinaturaToques = null;
    _abrirDestino = null;
    _destinoPendente = null;
    authProvider.removeListener(_reagirAuth);
    if (authProvider.antesDeSair == removerDispositivo) {
      authProvider.antesDeSair = null;
    }
  }

  void _guardarToque(Map<String, String> dados) {
    final destino = DestinoPush.deDados(dados);
    if (destino == null || _descartado) return;
    _destinoPendente = destino;
    _abrirPendente();
  }

  void _abrirPendente() {
    final destino = _destinoPendente;
    final abrir = _abrirDestino;
    final usuarioId = authProvider.usuario?.id;
    if (destino == null || abrir == null || usuarioId == null) return;
    _destinoPendente = null;
    if (destino.para == usuarioId) abrir(destino);
  }

  bool _sessaoAtual(int geracao) =>
      !_descartado &&
      _geracaoAtiva == geracao &&
      authProvider.estaLogado &&
      authProvider.geracaoSessao == geracao;

  Future<void> _registrar(String token) async {
    _token = token;
    try {
      await repository.registrar(token);
    } catch (_) {}
  }

  void _reagirAuth() {
    if (authProvider.estaLogado || _geracaoAtiva == null) return;
    _desativar();
    _apagarToken();
  }

  void _desativar() {
    _geracaoAtiva = null;
    _token = null;
    _assinatura?.cancel();
    _assinatura = null;
  }

  void _apagarToken() {
    unawaited(service.apagarToken().catchError((Object _) {}));
  }
}
