import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_api_client.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_exceptions.dart';
import 'package:pesque_fale_app/features/chat/data/mutuos_repository_http.dart';
import 'package:pesque_fale_app/features/chat/domain/contato_mutuo.dart';

import '../../auth/support/fake_token_storage.dart';

const _baseUrl = 'http://test.local/v1';

http.Response _json(Object corpo, int status) => http.Response(
  jsonEncode(corpo),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _resposta = {
  'data': [
    {
      'id': 'u-bruno',
      'nome': 'Bruno',
      'username': 'bruno',
      'fotoPerfil': 'https://res.cloudinary.com/demo/image/upload/bruno.jpg',
    },
    {'id': 'u-carla', 'nome': 'Carla', 'username': null, 'fotoPerfil': null},
  ],
  'meta': {'total': 42, 'pagina': 2, 'porPagina': 20},
};

void main() {
  late List<http.Request> requisicoes;

  MutuosRepositoryHttp repositorio(
    Future<http.Response> Function(http.Request) responder,
  ) {
    requisicoes = [];
    return MutuosRepositoryHttp(
      apiClient: ConversasApiClient(
        baseUrl: _baseUrl,
        tokenStorage: FakeTokenStorage('token-1'),
        client: MockClient((request) {
          requisicoes.add(request);
          return responder(request);
        }),
      ),
    );
  }

  Future<PaginaMutuos> listar(MutuosRepositoryHttp repo) =>
      repo.listarSemConversa(pagina: 2, porPagina: 20);

  test('chama GET /chats/mutuos-sem-conversa com a página e o token', () async {
    final repo = repositorio((_) async => _json(_resposta, 200));

    await listar(repo);

    final req = requisicoes.single;
    expect(req.method, 'GET');
    expect(req.url.path, '/v1/chats/mutuos-sem-conversa');
    expect(req.url.queryParameters, {'pagina': '2', 'porPagina': '20'});
    expect(req.headers['Authorization'], 'Bearer token-1');
  });

  test('devolve os contatos e o total do meta', () async {
    final repo = repositorio((_) async => _json(_resposta, 200));

    final pagina = await listar(repo);

    expect(pagina.total, 42);
    expect(pagina.itens.map((c) => c.id), ['u-bruno', 'u-carla']);
    final bruno = pagina.itens.first;
    expect(bruno.nome, 'Bruno');
    expect(bruno.username, 'bruno');
    expect(
      bruno.fotoPerfil,
      'https://res.cloudinary.com/demo/image/upload/bruno.jpg',
    );
    expect(pagina.itens.last.username, isNull);
    expect(pagina.itens.last.fotoPerfil, isNull);
  });

  test('sem meta, o total é a quantidade de itens', () async {
    final repo = repositorio(
      (_) async => _json({'data': _resposta['data']}, 200),
    );

    final pagina = await listar(repo);

    expect(pagina.total, 2);
  });

  test('401 vira NaoAutenticadoException', () async {
    final repo = repositorio(
      (_) async => _json({'error': 'TOKEN_INVALIDO', 'message': 'x'}, 401),
    );

    await expectLater(listar(repo), throwsA(isA<NaoAutenticadoException>()));
  });

  test('500 vira InternalServerException', () async {
    final repo = repositorio(
      (_) async => _json({'error': 'INTERNAL_ERROR', 'message': 'x'}, 500),
    );

    await expectLater(listar(repo), throwsA(isA<InternalServerException>()));
  });

  test('falha de rede vira NetworkException', () async {
    final repo = repositorio((_) async => throw http.ClientException('off'));

    await expectLater(listar(repo), throwsA(isA<NetworkException>()));
  });
}
