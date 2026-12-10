import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';

import '../support/api_refresh_falsa.dart';
import '../support/fake_token_storage.dart';
import '../support/jwt_teste.dart';

void main() {
  final agora = DateTime.utc(2026, 12, 10, 12);

  late ApiRefreshFalsa api;
  late FakeTokenStorage storage;
  late RenovadorSessao renovador;
  late ClienteAutenticado cliente;
  late List<String?> tokensEnviados;
  late int encerramentos;

  setUp(() {
    api = ApiRefreshFalsa();
    storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
    renovador = RenovadorSessao(
      apiClient: api.apiClient,
      tokenStorage: storage,
      agora: () => agora,
    );
    encerramentos = 0;
    renovador.aoEncerrar = () => encerramentos++;
    cliente = ClienteAutenticado(renovador: renovador);
    tokensEnviados = [];
  });

  RequisicaoAutenticada requisicao({
    Set<String> aceitos = const {'acesso-novo'},
  }) {
    return (token) async {
      tokensEnviados.add(token);
      return http.Response(
        aceitos.contains(token) ? 'ok' : 'negado',
        aceitos.contains(token) ? 200 : 401,
      );
    };
  }

  test('resposta que não é 401 volta direto, sem renovar', () async {
    final resposta = await cliente.enviar(
      requisicao(aceitos: {'acesso-velho'}),
    );

    expect(resposta.statusCode, 200);
    expect(tokensEnviados, ['acesso-velho']);
    expect(api.refreshEnviados, isEmpty);
  });

  test('401 renova uma vez e repete com o token novo', () async {
    final resposta = await cliente.enviar(requisicao());

    expect(resposta.statusCode, 200);
    expect(resposta.body, 'ok');
    expect(tokensEnviados, ['acesso-velho', 'acesso-novo']);
    expect(api.refreshEnviados, ['refresh-velho']);
  });

  test('401 de novo depois de renovar não entra em laço', () async {
    final resposta = await cliente.enviar(requisicao(aceitos: const {}));

    expect(resposta.statusCode, 401);
    expect(tokensEnviados, ['acesso-velho', 'acesso-novo']);
    expect(api.refreshEnviados, hasLength(1));
  });

  test('duas requisições com 401 ao mesmo tempo renovam uma vez só', () async {
    api.segurar = true;

    final a = cliente.enviar(requisicao());
    final b = cliente.enviar(requisicao());
    await pumpEventQueue();
    api.liberar();
    final respostas = await Future.wait([a, b]);

    expect(respostas.map((r) => r.statusCode), [200, 200]);
    expect(api.refreshEnviados, ['refresh-velho']);
    expect(tokensEnviados.where((t) => t == 'acesso-novo'), hasLength(2));
  });

  test(
    '401 que chega depois de outra renovação usa o token já renovado',
    () async {
      await cliente.enviar(requisicao());
      tokensEnviados.clear();

      final atrasada = Completer<http.Response>();
      final resposta = cliente.enviar((token) {
        tokensEnviados.add(token);
        if (token == 'acesso-novo' && tokensEnviados.length == 1) {
          return atrasada.future;
        }
        return Future.value(http.Response('ok', 200));
      });
      await pumpEventQueue();
      storage.token = 'acesso-de-outra-renovacao';
      atrasada.complete(http.Response('negado', 401));

      expect((await resposta).statusCode, 200);
      expect(tokensEnviados, ['acesso-novo', 'acesso-de-outra-renovacao']);
      expect(api.refreshEnviados, ['refresh-velho']);
    },
  );

  test(
    'renovação recusada devolve o 401 original e encerra a sessão',
    () async {
      api.responder = (_) => ApiRefreshFalsa.recusado();

      final resposta = await cliente.enviar(requisicao());

      expect(resposta.statusCode, 401);
      expect(resposta.body, 'negado');
      expect(tokensEnviados, ['acesso-velho']);
      expect(encerramentos, 1);
    },
  );

  test(
    'várias requisições com a renovação recusada encerram uma vez só',
    () async {
      api.segurar = true;
      api.responder = (_) => ApiRefreshFalsa.recusado();

      final chamadas = [
        for (var i = 0; i < 3; i++) cliente.enviar(requisicao()),
      ];
      await pumpEventQueue();
      api.liberar();
      final respostas = await Future.wait(chamadas);

      expect(respostas.map((r) => r.statusCode), [401, 401, 401]);
      expect(api.refreshEnviados, hasLength(1));
      expect(encerramentos, 1);
    },
  );

  test(
    'sem rede na renovação devolve o 401 original e mantém a sessão',
    () async {
      api.responder = (_) => throw http.ClientException('sem rede');

      final resposta = await cliente.enviar(requisicao());

      expect(resposta.statusCode, 401);
      expect(storage.token, 'acesso-velho');
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    },
  );

  test(
    '/auth/refresh com 500 depois de um 401 devolve o 401 original',
    () async {
      api.responder = (_) => ApiRefreshFalsa.erroServidor();

      final resposta = await cliente.enviar(requisicao());

      expect(resposta.statusCode, 401);
      expect(resposta.body, 'negado');
      expect(tokensEnviados, ['acesso-velho']);
      expect(storage.token, 'acesso-velho');
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    },
  );

  test('erro inesperado depois de um 401 devolve o 401 original', () async {
    api.responder = (_) => throw StateError('falha inesperada');

    final resposta = await cliente.enviar(requisicao());

    expect(resposta.statusCode, 401);
    expect(resposta.body, 'negado');
    expect(encerramentos, 0);
  });

  for (final (nome, falha) in <(String, http.Response Function(String))>[
    ('500', (_) => ApiRefreshFalsa.erroServidor()),
    ('sem rede', (_) => throw http.ClientException('sem rede')),
  ]) {
    test('renovação antecipada com $nome envia com o token atual', () async {
      final token = jwtQueExpiraEm(agora.add(const Duration(seconds: 30)));
      storage.token = token;
      api.responder = falha;

      final resposta = await cliente.enviar(requisicao(aceitos: {token}));

      expect(resposta.statusCode, 200);
      expect(tokensEnviados, [token]);
      expect(storage.token, token);
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    });
  }

  test(
    'relógio adiantado 2 dias: várias requisições chamam /auth/refresh no máximo uma vez',
    () async {
      final inicial = jwtQueExpiraEm(agora.add(const Duration(hours: 23)));
      final renovado = jwtQueExpiraEm(agora.add(const Duration(hours: 24)));
      storage.token = inicial;
      api.responder = (_) => ApiRefreshFalsa.par(renovado, 'refresh-novo');
      cliente = ClienteAutenticado(
        renovador: RenovadorSessao(
          apiClient: api.apiClient,
          tokenStorage: storage,
          agora: () => agora.add(const Duration(days: 2)),
        ),
      );

      for (var i = 0; i < 5; i++) {
        final resposta = await cliente.enviar(
          requisicao(aceitos: {inicial, renovado}),
        );
        expect(resposta.statusCode, 200);
      }

      expect(api.refreshEnviados, hasLength(1));
      expect(tokensEnviados.skip(1), everyElement(renovado));
    },
  );

  test('sem sessão envia sem token e não tenta renovar no 401', () async {
    storage = FakeTokenStorage();
    renovador = RenovadorSessao(
      apiClient: api.apiClient,
      tokenStorage: storage,
    );
    cliente = ClienteAutenticado(renovador: renovador);

    final resposta = await cliente.enviar(requisicao());

    expect(resposta.statusCode, 401);
    expect(tokensEnviados, [null]);
    expect(api.refreshEnviados, isEmpty);
  });

  test(
    'token perto de vencer é renovado antes da primeira tentativa',
    () async {
      storage.token = jwtQueExpiraEm(agora.add(const Duration(seconds: 30)));

      final resposta = await cliente.enviar(requisicao());

      expect(resposta.statusCode, 200);
      expect(tokensEnviados, ['acesso-novo']);
    },
  );

  test('multipart é montado de novo na repetição', () async {
    final corpos = <String>[];
    final http.Client servidor = MockClient((request) async {
      corpos.add(request.body);
      final autorizado =
          request.headers['Authorization'] == 'Bearer acesso-novo';
      return http.Response('', autorizado ? 201 : 401);
    });
    var montagens = 0;

    final resposta = await cliente.enviar((token) async {
      montagens++;
      final multipart =
          http.MultipartRequest(
              'POST',
              Uri.parse('https://api.teste/v1/upload'),
            )
            ..headers['Authorization'] = 'Bearer $token'
            ..files.add(
              http.MultipartFile.fromBytes('imagem', [
                1,
                2,
                3,
              ], filename: 'a.jpg'),
            );
      return http.Response.fromStream(await servidor.send(multipart));
    });

    expect(resposta.statusCode, 201);
    expect(montagens, 2);
    expect(corpos, hasLength(2));
    expect(corpos.every((c) => c.contains('filename="a.jpg"')), isTrue);
  });
}
