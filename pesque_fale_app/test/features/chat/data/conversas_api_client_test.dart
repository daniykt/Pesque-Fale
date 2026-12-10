import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/auth/data/cliente_autenticado.dart';
import 'package:pesque_fale_app/features/auth/data/renovador_sessao.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_api_client.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';

import '../../auth/support/api_refresh_falsa.dart';
import '../../auth/support/fake_token_storage.dart';

void main() {
  late ApiRefreshFalsa api;
  late FakeTokenStorage storage;
  late List<http.Request> requisicoes;
  late int encerramentos;
  late ConversasApiClient cliente;

  setUp(() {
    api = ApiRefreshFalsa();
    storage = FakeTokenStorage('acesso-velho', 'refresh-velho');
    requisicoes = [];
    encerramentos = 0;
    final renovador = RenovadorSessao(
      apiClient: api.apiClient,
      tokenStorage: storage,
    )..aoEncerrar = () => encerramentos++;
    cliente = ConversasApiClient(
      baseUrl: 'https://api.teste/v1',
      tokenStorage: storage,
      clienteAutenticado: ClienteAutenticado(renovador: renovador),
      client: MockClient((request) async {
        requisicoes.add(request);
        if (request.headers['Authorization'] != 'Bearer acesso-novo') {
          return http.Response(jsonEncode({'error': 'TOKEN_INVALIDO'}), 401);
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );
  });

  List<String?> tokensEnviados() => [
    for (final r in requisicoes) r.headers['Authorization'],
  ];

  test('401 renova a sessão e repete a requisição', () async {
    final json = await cliente.listar();

    expect(json, {'data': []});
    expect(tokensEnviados(), ['Bearer acesso-velho', 'Bearer acesso-novo']);
    expect(api.refreshEnviados, ['refresh-velho']);
  });

  test('foto do chat é montada de novo na repetição', () async {
    await cliente.enviarImagem(
      outroId: 'u2',
      bytes: Uint8List.fromList([1, 2, 3]),
      nomeArquivo: 'foto.png',
    );

    expect(tokensEnviados(), ['Bearer acesso-velho', 'Bearer acesso-novo']);
    for (final r in requisicoes) {
      expect(r.url.path, '/v1/chats/imagem');
      expect(r.headers['content-type'], startsWith('multipart/form-data'));
      expect(r.body, contains('name="outroId"'));
      expect(r.body, contains('u2'));
      expect(r.body, contains('filename="foto.png"'));
      expect(r.body, contains('image/png'));
    }
  });

  test('renovação recusada lança NaoAutenticadoException como hoje', () async {
    api.responder = (_) => ApiRefreshFalsa.recusado();

    await expectLater(
      cliente.listar(),
      throwsA(isA<NaoAutenticadoException>()),
    );
    expect(requisicoes, hasLength(1));
    expect(encerramentos, 1);
  });
}
