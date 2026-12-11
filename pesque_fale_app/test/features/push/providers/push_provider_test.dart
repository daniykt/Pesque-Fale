import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/auth/data/auth_repository.dart';
import 'package:pesque_fale_app/features/auth/domain/auth_result.dart';
import 'package:pesque_fale_app/features/auth/domain/usuario.dart';
import 'package:pesque_fale_app/features/auth/providers/auth_provider.dart';
import 'package:pesque_fale_app/features/push/data/dispositivos_exceptions.dart';
import 'package:pesque_fale_app/features/push/data/dispositivos_repository.dart';
import 'package:pesque_fale_app/features/push/data/permissao_push_storage.dart';
import 'package:pesque_fale_app/features/push/data/push_service.dart';
import 'package:pesque_fale_app/features/push/domain/destino_push.dart';
import 'package:pesque_fale_app/features/push/providers/push_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.eventos);

  final List<String> eventos;

  @override
  Future<AuthResult> login({
    required String email,
    required String senha,
  }) async => const AuthResult(
    accessToken: 'acesso',
    usuario: Usuario(
      id: 'eu',
      nome: 'Ana',
      email: 'ana@teste.com',
      onboardingConcluido: true,
    ),
  );

  @override
  Future<void> logout() async => eventos.add('logout');

  @override
  Future<AuthResult> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required String confirmarSenha,
  }) async => throw UnimplementedError();
}

class _FakePushService implements PushService {
  _FakePushService(this.eventos);

  final List<String> eventos;
  bool inicia = true;
  bool concede = true;
  bool jaPermitido = false;
  String? token = 'token-1';
  Completer<bool>? permissaoPendente;
  final renovacoes = StreamController<String>.broadcast();
  final toquesController = StreamController<Map<String, String>>.broadcast();
  Map<String, String>? inicial;
  int leiturasDoInicial = 0;

  @override
  Future<bool> iniciar() async => inicia;

  @override
  Future<bool> pedirPermissao() async {
    eventos.add('pedirPermissao');
    final pendente = permissaoPendente;
    if (pendente != null) return pendente.future;
    return concede;
  }

  @override
  Future<bool> permitido() async => jaPermitido;

  @override
  Future<String?> obterToken() async => token;

  @override
  Stream<String> get tokenRenovado => renovacoes.stream;

  @override
  Future<void> apagarToken() async => eventos.add('apagarToken');

  @override
  Stream<Map<String, String>> get toques => toquesController.stream;

  @override
  Future<Map<String, String>?> toqueInicial() async {
    leiturasDoInicial++;
    return inicial;
  }
}

class _FakeDispositivosRepository implements DispositivosRepository {
  _FakeDispositivosRepository(this.eventos);

  final List<String> eventos;
  Object? erroAoRemover;
  Completer<void>? remocaoPendente;

  @override
  Future<void> registrar(String token) async => eventos.add('registrar:$token');

  @override
  Future<void> remover(String token) async {
    eventos.add('remover:$token');
    final erro = erroAoRemover;
    if (erro != null) throw erro;
    await remocaoPendente?.future;
  }
}

void main() {
  late List<String> eventos;
  late _FakePushService service;
  late _FakeDispositivosRepository repo;
  late AuthProvider auth;
  late PushProvider push;
  late PermissaoPushStorage permissao;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    eventos = [];
    service = _FakePushService(eventos);
    repo = _FakeDispositivosRepository(eventos);
    auth = AuthProvider(repository: _FakeAuthRepository(eventos));
    permissao = PermissaoPushStorage();
    push = PushProvider(
      service: service,
      repository: repo,
      authProvider: auth,
      permissaoStorage: permissao,
      tempoMaximoRemocao: const Duration(milliseconds: 50),
    );
  });

  tearDown(() => push.dispose());

  Future<void> entrar() => auth.login(email: 'ana@teste.com', senha: '123456');

  test('sem login não faz nada', () async {
    await push.aoEntrarNaHome();

    expect(eventos, isEmpty);
    expect(await permissao.jaPediu(), isFalse);
  });

  test('primeira entrada pede a permissão e registra o token', () async {
    await entrar();

    await push.aoEntrarNaHome();

    expect(eventos, ['pedirPermissao', 'registrar:token-1']);
    expect(await permissao.jaPediu(), isTrue);
  });

  test('entrar de novo na home na mesma sessão não repete nada', () async {
    await entrar();
    await push.aoEntrarNaHome();
    eventos.clear();

    await push.aoEntrarNaHome();

    expect(eventos, isEmpty);
  });

  test('a permissão é pedida uma vez só, mesmo em outra sessão', () async {
    await entrar();
    await push.aoEntrarNaHome();
    await auth.signOut();
    eventos.clear();
    service.jaPermitido = true;
    service.token = 'token-2';

    await entrar();
    await push.aoEntrarNaHome();

    expect(eventos, ['registrar:token-2']);
  });

  test('permissão negada não registra e não pede de novo', () async {
    service.concede = false;
    await entrar();
    await push.aoEntrarNaHome();
    await auth.signOut();
    eventos.clear();

    await entrar();
    await push.aoEntrarNaHome();

    expect(eventos, isEmpty);
  });

  test('Firebase indisponível não pede permissão nem registra', () async {
    service.inicia = false;
    await entrar();

    await push.aoEntrarNaHome();

    expect(eventos, isEmpty);
    expect(await permissao.jaPediu(), isFalse);
  });

  test('sem token não registra', () async {
    service.token = null;
    await entrar();

    await push.aoEntrarNaHome();

    expect(eventos, ['pedirPermissao']);
  });

  test('token renovado é registrado de novo', () async {
    await entrar();
    await push.aoEntrarNaHome();
    eventos.clear();

    service.renovacoes.add('token-novo');
    await Future<void>.delayed(Duration.zero);

    expect(eventos, ['registrar:token-novo']);
  });

  test('falha no registro não interrompe nada', () async {
    final falhando = _RepositorioQueFalha();
    push.dispose();
    push = PushProvider(
      service: service,
      repository: falhando,
      authProvider: auth,
      permissaoStorage: permissao,
    );
    await entrar();

    await expectLater(push.aoEntrarNaHome(), completes);
    expect(falhando.tentativas, 1);
  });

  group('logout', () {
    test('remove na API e apaga o token antes de apagar a sessão', () async {
      await entrar();
      await push.aoEntrarNaHome();
      eventos.clear();

      await auth.signOut();
      await Future<void>.delayed(Duration.zero);

      expect(eventos, ['remover:token-1', 'apagarToken', 'logout']);
      expect(auth.estaLogado, isFalse);
    });

    test('token renovado depois do logout é ignorado', () async {
      await entrar();
      await push.aoEntrarNaHome();
      await auth.signOut();
      eventos.clear();

      service.renovacoes.add('token-novo');
      await Future<void>.delayed(Duration.zero);

      expect(eventos, isEmpty);
    });

    test('falha na remoção não impede o logout', () async {
      repo.erroAoRemover = const DispositivoPushException(500);
      await entrar();
      await push.aoEntrarNaHome();

      await auth.signOut();

      expect(auth.estaLogado, isFalse);
      expect(eventos, contains('logout'));
    });

    test('API lenta não segura o logout além do tempo máximo', () async {
      repo.remocaoPendente = Completer<void>();
      await entrar();
      await push.aoEntrarNaHome();

      await auth.signOut().timeout(const Duration(seconds: 2));

      expect(auth.estaLogado, isFalse);
    });

    test('sem token registrado só apaga o token local', () async {
      service.concede = false;
      await entrar();
      await push.aoEntrarNaHome();
      eventos.clear();

      await auth.signOut();
      await Future<void>.delayed(Duration.zero);

      expect(eventos, ['apagarToken', 'logout']);
    });

    test('logout durante o pedido de permissão não registra', () async {
      service.permissaoPendente = Completer<bool>();
      await entrar();
      final entrada = push.aoEntrarNaHome();
      await Future<void>.delayed(Duration.zero);

      await auth.signOut();
      service.permissaoPendente!.complete(true);
      await entrada;

      expect(eventos.where((e) => e.startsWith('registrar')), isEmpty);
    });
  });

  group('sessão expirada', () {
    test('apaga o token local sem chamar a API', () async {
      await entrar();
      await push.aoEntrarNaHome();
      eventos.clear();

      auth.encerrarSessao();
      await Future<void>.delayed(Duration.zero);

      expect(eventos, ['apagarToken']);
    });

    test('token renovado depois de expirar é ignorado', () async {
      await entrar();
      await push.aoEntrarNaHome();
      auth.encerrarSessao();
      eventos.clear();

      service.renovacoes.add('token-novo');
      await Future<void>.delayed(Duration.zero);

      expect(eventos, isEmpty);
    });

    test('nova sessão depois de expirar registra de novo', () async {
      service.jaPermitido = true;
      await entrar();
      await push.aoEntrarNaHome();
      auth.encerrarSessao();
      eventos.clear();

      await entrar();
      await push.aoEntrarNaHome();

      expect(eventos, ['registrar:token-1']);
    });
  });

  test('dispose solta o gancho de logout e o ouvinte da sessão', () async {
    await entrar();
    await push.aoEntrarNaHome();
    push.dispose();
    eventos.clear();

    expect(auth.antesDeSair, isNull);
    await auth.signOut();
    await Future<void>.delayed(Duration.zero);

    expect(eventos, ['logout']);
  });

  group('toque no push', () {
    late List<DestinoPush> abertos;

    void abrir(DestinoPush destino) => abertos.add(destino);

    setUp(() => abertos = []);

    Map<String, String> seguiu({String para = 'eu'}) => {
      'tipo': 'seguindo',
      'para': para,
      'deId': 'ana',
    };

    test(
      'app aberto pelo push abre o destino quando a home fica pronta',
      () async {
        service.inicial = seguiu();
        await entrar();
        push.prepararNavegacao(abrir);

        await push.aoEntrarNaHome();

        expect(abertos.single, isA<DestinoPerfil>());
        expect((abertos.single as DestinoPerfil).usuarioId, 'ana');
      },
    );

    test('push de outra conta é ignorado', () async {
      service.inicial = seguiu(para: 'outra-conta');
      await entrar();
      push.prepararNavegacao(abrir);

      await push.aoEntrarNaHome();

      expect(abertos, isEmpty);
    });

    test('o toque inicial é lido uma vez só', () async {
      service.inicial = seguiu();
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();
      await auth.signOut();

      await entrar();
      await push.aoEntrarNaHome();

      expect(service.leiturasDoInicial, 1);
      expect(abertos, hasLength(1));
    });

    test('toque com a home aberta abre na hora', () async {
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();

      service.toquesController.add({
        'tipo': 'comentario',
        'para': 'eu',
        'postId': 'post-1',
      });
      await Future<void>.delayed(Duration.zero);

      expect((abertos.single as DestinoPublicacao).postId, 'post-1');
    });

    test('toque com dados inválidos é ignorado', () async {
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();

      service.toquesController.add({'tipo': 'curtida', 'para': 'eu'});
      await Future<void>.delayed(Duration.zero);

      expect(abertos, isEmpty);
    });

    test('destino espera a home ficar pronta', () async {
      await entrar();
      await push.aoEntrarNaHome();

      service.toquesController.add(seguiu());
      await Future<void>.delayed(Duration.zero);
      expect(abertos, isEmpty);

      push.prepararNavegacao(abrir);

      expect(abertos, hasLength(1));
    });

    test('toque sem login espera o login da mesma conta', () async {
      await entrar();
      await push.aoEntrarNaHome();
      await auth.signOut();

      service.toquesController.add(seguiu());
      await Future<void>.delayed(Duration.zero);
      push.prepararNavegacao(abrir);
      expect(abertos, isEmpty);

      await entrar();
      await push.aoEntrarNaHome();

      expect(abertos, hasLength(1));
    });

    test('toque sem login para outra conta é descartado no login', () async {
      await entrar();
      await push.aoEntrarNaHome();
      await auth.signOut();

      service.toquesController.add(seguiu(para: 'outra-conta'));
      await Future<void>.delayed(Duration.zero);
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();

      expect(abertos, isEmpty);
    });

    test('home fechada solta a navegação', () async {
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();
      push.soltarNavegacao(abrir);

      service.toquesController.add(seguiu());
      await Future<void>.delayed(Duration.zero);

      expect(abertos, isEmpty);
    });

    test('soltar outra navegação não solta a atual', () async {
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();
      push.soltarNavegacao((_) {});

      service.toquesController.add(seguiu());
      await Future<void>.delayed(Duration.zero);

      expect(abertos, hasLength(1));
    });

    test('Firebase indisponível não lê toques', () async {
      service.inicia = false;
      service.inicial = seguiu();
      await entrar();
      push.prepararNavegacao(abrir);

      await push.aoEntrarNaHome();

      expect(service.leiturasDoInicial, 0);
      expect(abertos, isEmpty);
    });

    test('dispose para de ouvir os toques', () async {
      await entrar();
      push.prepararNavegacao(abrir);
      await push.aoEntrarNaHome();
      push.dispose();

      service.toquesController.add(seguiu());
      await Future<void>.delayed(Duration.zero);

      expect(abertos, isEmpty);
      expect(service.toquesController.hasListener, isFalse);
    });
  });
}

class _RepositorioQueFalha implements DispositivosRepository {
  int tentativas = 0;

  @override
  Future<void> registrar(String token) async {
    tentativas++;
    throw const DispositivoPushException(503);
  }

  @override
  Future<void> remover(String token) async {}
}
