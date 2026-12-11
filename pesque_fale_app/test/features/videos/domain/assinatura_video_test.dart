import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/videos/domain/assinatura_video.dart';

void main() {
  final json = {
    'uploadUrl': 'https://api.cloudinary.com/v1_1/c/video/upload',
    'campos': {
      'allowed_formats': 'mp4,mov,webm',
      'overwrite': 'false',
      'public_id': 'videos/u/1',
      'timestamp': '1700000000',
      'api_key': '123',
      'signature': 'abc',
    },
    'publicId': 'videos/u/1',
    'expiraEm': '2026-12-11T15:00:00.000Z',
    'reduzidoNoUpload': true,
    'duracaoMaxima': 30,
    'tamanhoMaximo': 104857600,
  };

  test('lê a resposta da API', () {
    final a = AssinaturaVideo.fromJson(json);

    expect(a.uploadUrl, json['uploadUrl']);
    expect(a.campos, json['campos']);
    expect(a.publicId, 'videos/u/1');
    expect(a.expiraEm, DateTime.utc(2026, 12, 11, 15));
    expect(a.reduzidoNoUpload, isTrue);
    expect(a.duracaoMaxima, 30);
    expect(a.tamanhoMaximo, 104857600);
  });

  test('campos que não são texto viram texto', () {
    final a = AssinaturaVideo.fromJson({
      ...json,
      'campos': {'timestamp': 1700000000, 'overwrite': false},
    });

    expect(a.campos, {'timestamp': '1700000000', 'overwrite': 'false'});
  });

  test('resposta incompleta lança FormatException', () {
    for (final faltando in ['campos', 'expiraEm', 'uploadUrl']) {
      final incompleto = Map<String, dynamic>.of(json)..remove(faltando);
      expect(
        () => AssinaturaVideo.fromJson(incompleto),
        throwsFormatException,
        reason: faltando,
      );
    }
  });

  test('vale até 5 minutos antes de expirar', () {
    final a = AssinaturaVideo.fromJson(json);
    final expira = DateTime.utc(2026, 12, 11, 15);

    expect(a.validaEm(expira.subtract(const Duration(minutes: 30))), isTrue);
    expect(a.validaEm(expira.subtract(const Duration(minutes: 6))), isTrue);
    expect(a.validaEm(expira.subtract(const Duration(minutes: 5))), isFalse);
    expect(a.validaEm(expira.add(const Duration(minutes: 1))), isFalse);
  });
}
