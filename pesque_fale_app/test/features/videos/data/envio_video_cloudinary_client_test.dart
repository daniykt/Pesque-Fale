import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pesque_fale_app/features/videos/data/envio_video_cloudinary_client.dart';
import 'package:pesque_fale_app/features/videos/data/videos_exceptions.dart';
import 'package:pesque_fale_app/features/videos/domain/arquivo_video.dart';
import 'package:pesque_fale_app/features/videos/domain/assinatura_video.dart';

void main() {
  final assinatura = AssinaturaVideo(
    uploadUrl: 'https://api.cloudinary.com/v1_1/nuvem/video/upload',
    campos: const {
      'allowed_formats': 'mp4,mov,webm',
      'overwrite': 'false',
      'public_id': 'videos/u/1',
      'timestamp': '1700000000',
      'api_key': '123',
      'signature': 'assinatura-secreta',
    },
    publicId: 'videos/u/1',
    expiraEm: DateTime.utc(2026, 12, 11, 15),
    reduzidoNoUpload: true,
    duracaoMaxima: 30,
    tamanhoMaximo: 104857600,
  );

  final conteudo = utf8.encode('x' * 200000);
  var aberturas = 0;
  ArquivoVideo arquivo() => ArquivoVideo(
    nome: 'pescaria.mp4',
    tamanho: conteudo.length,
    abrir: () {
      aberturas++;
      return Stream.fromIterable([
        for (var i = 0; i < conteudo.length; i += 50000)
          conteudo.sublist(i, (i + 50000).clamp(0, conteudo.length)),
      ]);
    },
  );

  setUp(() => aberturas = 0);

  http.Response json(int status, Object corpo) => http.Response(
    jsonEncode(corpo),
    status,
    headers: {'content-type': 'application/json'},
  );

  test('envia o arquivo e os campos assinados direto ao Cloudinary', () async {
    late http.Request enviada;
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient((r) async {
        enviada = r;
        return json(200, {
          'secure_url':
              'https://res.cloudinary.com/nuvem/video/upload/v1/videos/u/1.mp4',
        });
      }),
    );

    final url = await cliente.enviar(arquivo(), assinatura);

    expect(
      url,
      'https://res.cloudinary.com/nuvem/video/upload/v1/videos/u/1.mp4',
    );
    expect(enviada.method, 'POST');
    expect(enviada.url.toString(), assinatura.uploadUrl);
    expect(enviada.headers['Authorization'], isNull);
    expect(
      enviada.headers['content-type'],
      startsWith('multipart/form-data; boundary='),
    );
    expect(enviada.contentLength, enviada.bodyBytes.length);
    final corpo = latin1.decode(enviada.bodyBytes);
    for (final c in assinatura.campos.entries) {
      expect(corpo, contains('name="${c.key}"\r\n\r\n${c.value}\r\n'));
    }
    expect(corpo, contains('name="file"; filename="pescaria.mp4"'));
    expect(corpo, contains('x' * 200000));
    expect(aberturas, 1);
  });

  test('progresso cresce até 1', () async {
    final progressos = <double>[];
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient(
        (_) async => json(200, {'secure_url': 'https://v.mp4'}),
      ),
    );

    await cliente.enviar(arquivo(), assinatura, aoProgredir: progressos.add);

    expect(progressos.length, greaterThan(3));
    expect(progressos.last, 1.0);
    for (var i = 1; i < progressos.length; i++) {
      expect(progressos[i], greaterThanOrEqualTo(progressos[i - 1]));
    }
    expect(progressos.every((p) => p >= 0 && p <= 1), isTrue);
  });

  test('a mesma assinatura serve para tentar de novo', () async {
    var chamadas = 0;
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient((_) async {
        chamadas++;
        if (chamadas == 1) throw http.ClientException('caiu');
        return json(200, {'secure_url': 'https://v.mp4'});
      }),
    );

    await expectLater(
      cliente.enviar(arquivo(), assinatura),
      throwsA(isA<SemConexaoVideosException>()),
    );
    expect(await cliente.enviar(arquivo(), assinatura), 'https://v.mp4');
    expect(aberturas, 2);
  });

  test('cancelar vira EnvioVideoCanceladoException', () async {
    final cancelar = Completer<void>();
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient((r) async {
        cancelar.complete();
        await Future<void>.delayed(Duration.zero);
        throw http.RequestAbortedException(r.url);
      }),
    );

    await expectLater(
      cliente.enviar(arquivo(), assinatura, cancelamento: cancelar.future),
      throwsA(isA<EnvioVideoCanceladoException>()),
    );
  });

  test('assinatura vencida vira AssinaturaVideoExpiradaException', () async {
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient(
        (_) async => json(400, {
          'error': {
            'message':
                'Stale request - reported time is 2026-12-11 more than 1 hour ago',
          },
        }),
      ),
    );

    await expectLater(
      cliente.enviar(arquivo(), assinatura),
      throwsA(isA<AssinaturaVideoExpiradaException>()),
    );
  });

  test('recusa do Cloudinary não mostra a mensagem em inglês', () async {
    final cliente = EnvioVideoCloudinaryClient(
      client: MockClient(
        (_) async => json(400, {
          'error': {'message': 'Video file format not allowed'},
        }),
      ),
    );

    try {
      await cliente.enviar(arquivo(), assinatura);
      fail('deveria lançar');
    } on VideoRecusadoException catch (e) {
      expect(
        e.mensagem,
        'Não foi possível enviar este vídeo. Escolha um vídeo MP4, MOV ou WEBM de até 100 MB.',
      );
      expect(e.mensagem, isNot(contains('format')));
    }
  });

  test('erro 5xx ou resposta sem URL vira VideosException genérica', () async {
    for (final resposta in [
      http.Response('falhou', 502),
      json(200, {'public_id': 'videos/u/1'}),
      json(200, {'secure_url': 'http://inseguro.mp4'}),
    ]) {
      final cliente = EnvioVideoCloudinaryClient(
        client: MockClient((_) async => resposta),
      );
      await expectLater(
        cliente.enviar(arquivo(), assinatura),
        throwsA(
          isA<VideosException>().having(
            (e) => e.runtimeType,
            'tipo',
            VideosException,
          ),
        ),
      );
    }
  });
}
