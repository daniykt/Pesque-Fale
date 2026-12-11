import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_api_client.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/data/sugestoes_ponto_repository_http.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/nova_sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/status_sugestao.dart';

import '../../auth/support/fake_token_storage.dart';

void main() {
  late List<http.Request> requisicoes;

  SugestoesPontoRepositoryHttp repositorio(Object corpo, [int status = 200]) {
    requisicoes = [];
    return SugestoesPontoRepositoryHttp(
      apiClient: SugestoesPontoApiClient(
        baseUrl: 'https://api.teste/v1',
        tokenStorage: FakeTokenStorage('token-1'),
        client: MockClient((request) async {
          requisicoes.add(request);
          return http.Response(jsonEncode(corpo), status);
        }),
      ),
    );
  }

  Map<String, dynamic> sugestaoJson(String id) => {
    'id': id,
    'nome': 'Sugestão $id',
    'latitude': -21.6,
    'longitude': -48.3,
    'cidade': 'Matão',
    'estado': 'SP',
    'tipo': 'rio',
    'status': 'pendente',
    'criadoEm': '2026-12-10T12:00:00.000Z',
  };

  test('criar manda o toJson da nova sugestão e lê a resposta', () async {
    final repo = repositorio({'data': sugestaoJson('s1')}, 201);

    final criada = await repo.criar(
      const NovaSugestaoPonto(
        nome: ' Prainha ',
        latitude: -21.6,
        longitude: -48.3,
        cidade: 'Matão',
        estado: 'sp',
        tipo: TipoPonto.rio,
      ),
    );

    expect(criada.id, 's1');
    expect(jsonDecode(requisicoes.single.body), {
      'nome': 'Prainha',
      'latitude': -21.6,
      'longitude': -48.3,
      'cidade': 'Matão',
      'estado': 'SP',
      'tipo': 'rio',
    });
  });

  test('listarMinhas usa os números do meta da API', () async {
    final repo = repositorio({
      'data': [sugestaoJson('s1'), sugestaoJson('s2')],
      'meta': {'total': 7, 'pagina': 1, 'porPagina': 2},
    });

    final pagina = await repo.listarMinhas(porPagina: 2);

    expect(pagina.items.map((s) => s.id), ['s1', 's2']);
    expect(pagina.total, 7);
    expect(pagina.porPagina, 2);
    expect(pagina.temMais, isTrue);
  });

  test('listarParaModeracao manda o status e lê quem sugeriu', () async {
    final repo = repositorio({
      'data': [
        {
          ...sugestaoJson('s1'),
          'sugeridoPor': {'id': 'u1', 'nome': 'Bruno', 'username': 'bruno'},
        },
      ],
      'meta': {'total': 1, 'pagina': 1, 'porPagina': 20},
    });

    final pagina = await repo.listarParaModeracao(
      status: StatusSugestao.rejeitada,
    );

    expect(requisicoes.single.url.queryParameters['status'], 'rejeitada');
    expect(pagina.items.single.sugeridoPor?.nome, 'Bruno');
    expect(pagina.temMais, isFalse);
  });

  test('aprovar devolve o ponto criado', () async {
    final repo = repositorio({
      'data': {
        'id': 'p1',
        'nome': 'Prainha',
        'latitude': -21.6,
        'longitude': -48.3,
        'cidade': 'Matão',
        'estado': 'SP',
        'tipo': 'rio',
        'fotoCapa': 'https://res.cloudinary.com/nuvem/image/upload/x.jpg',
        'criadoPor': '69397c7f-3249-451c-98b4-6fb7dda07e3e',
      },
    }, 201);

    final ponto = await repo.aprovar('s1');

    expect(ponto.id, 'p1');
    expect(ponto.fotoCapa, isNotNull);
    expect(ponto.criadoPor, '69397c7f-3249-451c-98b4-6fb7dda07e3e');
  });

  test('rejeitar devolve a sugestão com o motivo', () async {
    final repo = repositorio({
      'data': {
        ...sugestaoJson('s1'),
        'status': 'rejeitada',
        'motivoRejeicao': 'Já existe.',
      },
    });

    final rejeitada = await repo.rejeitar('s1', motivo: 'Já existe.');

    expect(rejeitada.status, StatusSugestao.rejeitada);
    expect(rejeitada.motivoRejeicao, 'Já existe.');
  });
}
