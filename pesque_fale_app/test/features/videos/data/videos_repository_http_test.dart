import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/videos/data/envio_video_cloudinary_client.dart';
import 'package:pesque_fale_app/features/videos/data/videos_api_client.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/data/videos_repository_http.dart';

import '../../auth/support/fake_token_storage.dart';

void main() {
  final enviadas = <http.Request>[];

  VideosRepositoryHttp repositorio(http.Response resposta) {
    enviadas.clear();
    return VideosRepositoryHttp(
      apiClient: VideosApiClient(
        baseUrl: 'https://api.teste/v1',
        tokenStorage: FakeTokenStorage('token'),
        client: MockClient((r) async {
          enviadas.add(r);
          return resposta;
        }),
      ),
      envioClient: EnvioVideoCloudinaryClient(
        client: MockClient((_) async => fail('não deve enviar ao Cloudinary')),
      ),
    );
  }

  http.Response json(int status, Object corpo) => http.Response(
    jsonEncode(corpo),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  test('assinar devolve a assinatura da API', () async {
    final repo = repositorio(
      json(201, {
        'data': {
          'uploadUrl': 'https://api.cloudinary.com/v1_1/c/video/upload',
          'campos': {'public_id': 'videos/u/1', 'signature': 'abc'},
          'publicId': 'videos/u/1',
          'expiraEm': '2026-12-11T15:00:00.000Z',
          'reduzidoNoUpload': false,
          'duracaoMaxima': 30,
          'tamanhoMaximo': 104857600,
        },
      }),
    );

    final a = await repo.assinar(tamanho: 50 * 1024 * 1024);

    expect(a.publicId, 'videos/u/1');
    expect(a.campos['signature'], 'abc');
    expect(a.reduzidoNoUpload, isFalse);
    expect(jsonDecode(enviadas.single.body), {'tamanho': 50 * 1024 * 1024});
  });

  test('assinatura incompleta vira erro do servidor', () async {
    final repo = repositorio(
      json(201, {
        'data': {'publicId': 'videos/u/1'},
      }),
    );

    await expectLater(
      repo.assinar(tamanho: 1),
      throwsA(isA<VideosException>()),
    );
  });

  test('publicar manda só o videoUrl e os dados, sem imagemUrl', () async {
    final repo = repositorio(
      json(201, {
        'data': {
          'id': 'v1',
          'autorId': 'u1',
          'imagemUrl': 'https://capa.jpg',
          'videoUrl': 'https://video.mp4',
          'videoDuracao': 12.4,
          'videoLargura': 720,
          'videoAltura': 1280,
        },
      }),
    );

    final p = await repo.publicar(
      videoUrl: 'https://video.mp4',
      descricao: 'Tucunaré',
      tags: const ['rio'],
    );

    expect(p.ehVideo, isTrue);
    expect(p.videoDuracao, 12.4);
    expect(jsonDecode(enviadas.single.body), {
      'videoUrl': 'https://video.mp4',
      'descricao': 'Tucunaré',
      'tags': ['rio'],
    });
  });

  test('listar lê a página e ignora o que não é vídeo', () async {
    final repo = repositorio(
      json(200, {
        'data': [
          {'id': 'v1', 'autorId': 'u', 'videoUrl': 'https://a.mp4'},
          {'id': 'f1', 'autorId': 'u', 'imagemUrl': 'https://f.jpg'},
          {'id': 'v2', 'autorId': 'u', 'videoUrl': 'https://b.mp4'},
        ],
        'meta': {'total': 23, 'pagina': 2, 'porPagina': 10},
      }),
    );

    final r = await repo.listar(pagina: 2);

    expect(r.items.map((p) => p.id), ['v1', 'v2']);
    expect(r.total, 23);
    expect(r.pagina, 2);
    expect(r.porPagina, 10);
    expect(enviadas.single.url.queryParameters['tipo'], 'video');
  });
}
