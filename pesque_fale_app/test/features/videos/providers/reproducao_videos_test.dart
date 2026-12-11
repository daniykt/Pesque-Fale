import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/feed/domain/publicacao.dart';
import 'package:pesque_fale_app/features/videos/domain/reprodutor_video.dart';
import 'package:pesque_fale_app/features/videos/providers/reproducao_videos.dart';

import '../support/reprodutor_falso.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = DateTime(2026, 12, 11);
  Publicacao video(int i) => Publicacao(
    id: 'v$i',
    autorId: 'a',
    autorNome: 'Ana',
    videoUrl: 'https://video/$i.mp4',
    criadoEm: data,
    atualizadoEm: data,
  );
  final videos = List.generate(5, video);

  late FabricaReprodutores fabrica;
  late ReproducaoVideos reproducao;

  setUp(() {
    fabrica = FabricaReprodutores();
    reproducao = ReproducaoVideos(
      criar: fabrica.criar,
      agendarDescarte: (descartar) => descartar(),
    );
  });

  ReprodutorFalso r(int i) => fabrica.doVideo('https://video/$i.mp4');

  test('focar cria o atual e pré-carrega só o próximo', () {
    reproducao.focar(videos, 0);

    expect(fabrica.criados.map((c) => c.url), [
      'https://video/0.mp4',
      'https://video/1.mp4',
    ]);
    expect(r(0).chamadas, ['iniciar']);
    expect(r(1).chamadas, ['iniciar']);
    expect(reproducao.atualId, 'v0');
  });

  test('o atual toca sem som quando fica pronto; o próximo não toca', () {
    reproducao.focar(videos, 0);

    r(0).ficarPronto();
    r(1).ficarPronto();

    expect(r(0).atual, SituacaoReprodutor.tocando);
    expect(r(0).volume, 0);
    expect(r(1).atual, SituacaoReprodutor.pronto);
    expect(r(1).vezes('tocar'), 0);
  });

  test('ao rolar, pausa o anterior, descarta os de fora e toca o novo', () {
    reproducao.focar(videos, 0);
    r(0).ficarPronto();
    r(1).ficarPronto();

    reproducao.focar(videos, 1);

    expect(r(0).descartado, isTrue);
    expect(r(0).vezes('pausar'), greaterThanOrEqualTo(1));
    expect(r(1).vezes('recomecar'), 1);
    expect(r(1).atual, SituacaoReprodutor.tocando);
    expect(reproducao.reprodutor('v0'), isNull);
    expect(reproducao.reprodutor('v2'), isNotNull);

    reproducao.focar(videos, 3);

    expect(r(1).descartado, isTrue);
    expect(r(2).descartado, isTrue);
    expect(fabrica.criados.where((c) => !c.descartado).map((c) => c.url), [
      'https://video/3.mp4',
      'https://video/4.mp4',
    ]);
  });

  test('o último vídeo não tem próximo para pré-carregar', () {
    reproducao.focar(videos, 4);

    expect(fabrica.criados.map((c) => c.url), ['https://video/4.mp4']);
  });

  test('um toque liga o som e ele continua ligado no próximo vídeo', () {
    reproducao.focar(videos, 0);
    r(0).ficarPronto();

    reproducao.alternarSom();

    expect(reproducao.comSom, isTrue);
    expect(r(0).volume, 1);

    r(1).ficarPronto();
    reproducao.focar(videos, 1);
    expect(r(1).volume, 1);

    reproducao.alternarSom();
    expect(r(1).volume, 0);
  });

  test('suspender pausa e só retoma quando todos os motivos saem', () {
    reproducao.focar(videos, 0);
    r(0).ficarPronto();

    reproducao.suspender(ReproducaoVideos.motivoRota);
    reproducao.suspender(ReproducaoVideos.motivoApp);
    expect(r(0).atual, SituacaoReprodutor.pronto);

    reproducao.retomar(ReproducaoVideos.motivoApp);
    expect(r(0).atual, SituacaoReprodutor.pronto);

    reproducao.retomar(ReproducaoVideos.motivoRota);
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  test('vídeo que fica pronto com a tela suspensa espera para tocar', () {
    reproducao.suspender(ReproducaoVideos.motivoApp);
    reproducao.focar(videos, 0);

    r(0).ficarPronto();
    expect(r(0).vezes('tocar'), 0);

    reproducao.retomar(ReproducaoVideos.motivoApp);
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  test('toca no máximo 2 vezes e depois pede "Assistir de novo"', () {
    reproducao.focar(videos, 0);
    r(0).ficarPronto();

    r(0).terminar();
    expect(r(0).vezes('recomecar'), 1);
    expect(r(0).atual, SituacaoReprodutor.tocando);
    expect(reproducao.pedeAssistirDeNovo('v0'), isFalse);

    r(0).terminar();
    expect(r(0).vezes('recomecar'), 1);
    expect(r(0).atual, SituacaoReprodutor.terminou);
    expect(reproducao.pedeAssistirDeNovo('v0'), isTrue);

    reproducao.assistirDeNovo('v0');
    expect(reproducao.pedeAssistirDeNovo('v0'), isFalse);
    expect(r(0).vezes('recomecar'), 2);
    expect(r(0).atual, SituacaoReprodutor.tocando);

    r(0).terminar();
    expect(r(0).vezes('recomecar'), 3);
  });

  test('voltar a um vídeo parado recomeça a contagem', () {
    reproducao.focar(videos, 0);
    r(0).ficarPronto();
    r(0).terminar();
    r(0).terminar();
    expect(reproducao.pedeAssistirDeNovo('v0'), isTrue);

    reproducao.focar(videos, 1);
    reproducao.focar(videos, 0);

    expect(reproducao.pedeAssistirDeNovo('v0'), isFalse);
  });

  test('tentar de novo troca o reprodutor que falhou', () {
    reproducao.focar(videos, 0);
    final antigo = r(0)..falhar();

    reproducao.tentarDeNovo('v0');

    expect(antigo.descartado, isTrue);
    expect(r(0), isNot(same(antigo)));
    expect(r(0).chamadas, ['iniciar']);
    r(0).ficarPronto();
    expect(r(0).atual, SituacaoReprodutor.tocando);
  });

  test('publicação sem videoUrl não cria reprodutor', () {
    final semVideo = Publicacao(
      id: 'f1',
      autorId: 'a',
      autorNome: 'Ana',
      criadoEm: data,
      atualizadoEm: data,
    );

    reproducao.focar([semVideo], 0);

    expect(fabrica.criados, isEmpty);
  });

  test('dispose descarta todos e ignora chamadas depois', () {
    reproducao.focar(videos, 0);

    reproducao.dispose();

    expect(fabrica.criados.every((c) => c.descartado), isTrue);
    r(0).ficarPronto();
    expect(r(0).vezes('tocar'), 0);
  });

  test('descarte padrão espera o quadro seguinte', () {
    final padrao = ReproducaoVideos(criar: fabrica.criar);
    padrao.focar(videos, 0);
    padrao.focar(videos, 2);

    expect(r(0).descartado, isFalse);
  });
}
