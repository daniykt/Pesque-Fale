import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pesque_fale_app/features/auth/data/auth_exceptions.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';

import '../support/api_refresh_falsa.dart';
import '../support/fake_token_storage.dart';
import '../support/jwt_teste.dart';

void main() {
  final agora = DateTime.utc(2026, 12, 10, 12);

  late DateTime relogio;
  late ApiRefreshFalsa api;
  late FakeTokenStorage storage;
  late RenovadorSessao renovador;
  late List<String> renovados;
  late int encerramentos;

  RenovadorSessao criar() {
    final r = RenovadorSessao(
      apiClient: api.apiClient,
      tokenStorage: storage,
      agora: () => relogio,
    );
    r.aoRenovar = renovados.add;
    r.aoEncerrar = () => encerramentos++;
    return r;
  }

  setUp(() {
    relogio = agora;
    api = ApiRefreshFalsa();
    storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
    renovados = [];
    encerramentos = 0;
    renovador = criar();
  });

  group('tokenValido', () {
    test('sem token devolve null e não chama a API', () async {
      storage = FakeTokenStorage();
      renovador = criar();

      expect(await renovador.tokenValido(), isNull);
      expect(api.refreshEnviados, isEmpty);
    });

    test('token com mais de 1 minuto de folga segue sem renovar', () async {
      final token = jwtQueExpiraEm(agora.add(const Duration(seconds: 61)));
      storage.token = token;

      expect(await renovador.tokenValido(), token);
      expect(api.refreshEnviados, isEmpty);
    });

    test('token que não é JWT segue sem renovar', () async {
      expect(await renovador.tokenValido(), 'acesso-velho');
      expect(api.refreshEnviados, isEmpty);
    });

    test('faltando menos de 1 minuto, renova antes de enviar', () async {
      storage.token = jwtQueExpiraEm(agora.add(const Duration(seconds: 59)));

      expect(await renovador.tokenValido(), 'acesso-novo');
      expect(api.refreshEnviados, ['refresh-velho']);
      expect(storage.token, 'acesso-novo');
      expect(storage.refreshToken, 'refresh-novo');
      expect(renovados, ['acesso-novo']);
    });

    test('token já vencido também renova', () async {
      storage.token = jwtQueExpiraEm(agora.subtract(const Duration(hours: 1)));

      expect(await renovador.tokenValido(), 'acesso-novo');
    });

    test('sem rede na renovação antecipada, segue com o token atual', () async {
      final token = jwtQueExpiraEm(agora.add(const Duration(seconds: 30)));
      storage.token = token;
      api.responder = (_) => throw http.ClientException('sem rede');

      expect(await renovador.tokenValido(), token);
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    });

    test(
      '/auth/refresh com 500 na renovação antecipada segue com o token atual',
      () async {
        final token = jwtQueExpiraEm(agora.add(const Duration(seconds: 30)));
        storage.token = token;
        api.responder = (_) => ApiRefreshFalsa.erroServidor();

        expect(await renovador.tokenValido(), token);
        expect(storage.token, token);
        expect(storage.refreshToken, 'refresh-velho');
        expect(encerramentos, 0);
      },
    );

    test(
      'erro inesperado na renovação antecipada segue com o token atual',
      () async {
        final token = jwtQueExpiraEm(agora.add(const Duration(seconds: 30)));
        storage.token = token;
        api.responder = (_) => throw StateError('falha inesperada');

        expect(await renovador.tokenValido(), token);
        expect(storage.refreshToken, 'refresh-velho');
        expect(encerramentos, 0);
      },
    );

    test(
      'relógio adiantado 2 dias: várias chamadas renovam no máximo uma vez',
      () async {
        relogio = agora.add(const Duration(days: 2));
        storage.token = jwtQueExpiraEm(agora.add(const Duration(hours: 23)));
        final renovado = jwtQueExpiraEm(agora.add(const Duration(hours: 24)));
        api.responder = (_) => ApiRefreshFalsa.par(renovado, 'refresh-novo');

        final tokens = [
          for (var i = 0; i < 5; i++) await renovador.tokenValido(),
        ];

        expect(api.refreshEnviados, hasLength(1));
        expect(tokens, everyElement(renovado));
        relogio = relogio.add(const Duration(hours: 1));
        expect(await renovador.tokenValido(), renovado);
        expect(api.refreshEnviados, hasLength(1));
      },
    );

    test('renovou há menos de 5 minutos: não renova antes de enviar', () async {
      await renovador.renovar(tokenRejeitado: 'acesso-velho');
      final vencendo = jwtQueExpiraEm(agora.add(const Duration(minutes: 5)));
      storage.token = vencendo;

      relogio = agora.add(const Duration(minutes: 4, seconds: 59));
      expect(await renovador.tokenValido(), vencendo);
      expect(api.refreshEnviados, hasLength(1));

      relogio = agora.add(const Duration(minutes: 5));
      expect(await renovador.tokenValido(), 'acesso-novo');
      expect(api.refreshEnviados, hasLength(2));
    });
  });

  group('renovar', () {
    test('troca o par, guarda e avisa o token novo', () async {
      final token = await renovador.renovar(tokenRejeitado: 'acesso-velho');

      expect(token, 'acesso-novo');
      expect(storage.token, 'acesso-novo');
      expect(storage.refreshToken, 'refresh-novo');
      expect(renovados, ['acesso-novo']);
      expect(encerramentos, 0);
    });

    test('chamadas simultâneas fazem uma renovação só', () async {
      api.segurar = true;

      final a = renovador.renovar(tokenRejeitado: 'acesso-velho');
      final b = renovador.renovar(tokenRejeitado: 'acesso-velho');
      final c = renovador.renovar();
      await pumpEventQueue();
      api.liberar();

      expect(await Future.wait([a, b, c]), [
        'acesso-novo',
        'acesso-novo',
        'acesso-novo',
      ]);
      expect(api.refreshEnviados, ['refresh-velho']);
      expect(renovados, ['acesso-novo']);
    });

    test(
      'token recusado que já foi trocado devolve o atual sem chamar a API',
      () async {
        storage.token = 'acesso-ja-renovado';

        final token = await renovador.renovar(tokenRejeitado: 'acesso-velho');

        expect(token, 'acesso-ja-renovado');
        expect(api.refreshEnviados, isEmpty);
      },
    );

    test(
      'depois de terminar, uma nova renovação chama a API de novo',
      () async {
        await renovador.renovar(tokenRejeitado: 'acesso-velho');
        api.responder = (_) => ApiRefreshFalsa.par('acesso-3', 'refresh-3');

        final token = await renovador.renovar(tokenRejeitado: 'acesso-novo');

        expect(token, 'acesso-3');
        expect(api.refreshEnviados, ['refresh-velho', 'refresh-novo']);
      },
    );

    test(
      'refresh recusado apaga os tokens e encerra a sessão uma vez',
      () async {
        api.segurar = true;
        api.responder = (_) => ApiRefreshFalsa.recusado();

        final chamadas = [
          for (var i = 0; i < 3; i++)
            renovador.renovar(tokenRejeitado: 'acesso-velho'),
        ];
        await pumpEventQueue();
        api.liberar();

        for (final chamada in chamadas) {
          await expectLater(chamada, throwsA(isA<SessaoInvalidaException>()));
        }
        expect(api.refreshEnviados, hasLength(1));
        expect(storage.token, isNull);
        expect(storage.refreshToken, isNull);
        expect(encerramentos, 1);
      },
    );

    test('depois de encerrada, nova falha não encerra de novo', () async {
      api.responder = (_) => ApiRefreshFalsa.recusado();
      await expectLater(
        renovador.renovar(tokenRejeitado: 'acesso-velho'),
        throwsA(isA<SessaoInvalidaException>()),
      );

      await expectLater(
        renovador.renovar(tokenRejeitado: 'acesso-velho'),
        throwsA(isA<SessaoInvalidaException>()),
      );

      expect(encerramentos, 1);
      expect(api.refreshEnviados, hasLength(1));
    });

    test('sessão sem refresh guardado encerra sem chamar a API', () async {
      storage.refreshToken = null;

      await expectLater(
        renovador.renovar(tokenRejeitado: 'acesso-velho'),
        throwsA(isA<SessaoInvalidaException>()),
      );
      expect(api.refreshEnviados, isEmpty);
      expect(storage.token, isNull);
      expect(encerramentos, 1);
    });

    test('sem rede mantém os tokens e não encerra', () async {
      api.responder = (_) => throw http.ClientException('sem rede');

      await expectLater(
        renovador.renovar(tokenRejeitado: 'acesso-velho'),
        throwsA(isA<NetworkException>()),
      );
      expect(storage.token, 'acesso-velho');
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    });

    test('erro do servidor mantém os tokens e não encerra', () async {
      api.responder = (_) => ApiRefreshFalsa.erroServidor();

      await expectLater(
        renovador.renovar(tokenRejeitado: 'acesso-velho'),
        throwsA(isA<InternalServerException>()),
      );
      expect(storage.refreshToken, 'refresh-velho');
      expect(encerramentos, 0);
    });

    test('logout durante a renovação não traz a sessão de volta', () async {
      api.segurar = true;

      final chamada = renovador.renovar(tokenRejeitado: 'acesso-velho');
      await pumpEventQueue();
      await storage.clearTokens();
      api.liberar();

      await expectLater(chamada, throwsA(isA<SessaoInvalidaException>()));
      expect(storage.token, isNull);
      expect(storage.refreshToken, isNull);
      expect(renovados, isEmpty);
      expect(encerramentos, 0);
    });

    test(
      'login em outra conta durante uma renovação recusada não é encerrado',
      () async {
        api.segurar = true;
        api.responder = (_) => ApiRefreshFalsa.recusado();

        final chamada = renovador.renovar(tokenRejeitado: 'acesso-velho');
        await pumpEventQueue();
        await storage.saveTokens(
          accessToken: 'acesso-b',
          refreshToken: 'refresh-b',
        );
        api.liberar();

        await expectLater(chamada, throwsA(isA<SessaoInvalidaException>()));
        expect(storage.token, 'acesso-b');
        expect(storage.refreshToken, 'refresh-b');
        expect(encerramentos, 0);
      },
    );
  });
}
