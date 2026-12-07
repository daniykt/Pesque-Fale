import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/clima/data/localizacao_service.dart';
import 'package:pesque_fale_app/features/nova_publicacao/data/sugestao_ponto_service.dart';

import '../support/fakes_nova_publicacao.dart';

const _aqui = LocalizacaoObtida(latitude: -21.6, longitude: -48.35);

void main() {
  test('busca pontos num raio de 5 km e devolve o mais próximo', () async {
    final pontos = FakePontosRepository(pontos: [pontoProximo, pontoTeste]);
    final service = SugestaoPontoService(
      localizacao: FakeLocalizacaoService(resultado: _aqui),
      pontosRepository: pontos,
    );

    final ponto = await service.buscarMaisProximo();

    expect(ponto, same(pontoProximo));
    final busca = pontos.buscas.single;
    expect(busca.lat, -21.6);
    expect(busca.lng, -48.35);
    expect(busca.incluirDistancia, isTrue);
    expect(busca.filtros.raioKm, 5);
  });

  test('sem ponto no raio devolve null', () async {
    final service = SugestaoPontoService(
      localizacao: FakeLocalizacaoService(resultado: _aqui),
      pontosRepository: FakePontosRepository(),
    );

    expect(await service.buscarMaisProximo(), isNull);
  });

  for (final motivo in MotivoSemLocalizacao.values) {
    test(
      'localização indisponível (${motivo.name}) não busca pontos',
      () async {
        final pontos = FakePontosRepository(pontos: [pontoProximo]);
        final service = SugestaoPontoService(
          localizacao: FakeLocalizacaoService(
            resultado: LocalizacaoIndisponivel(motivo),
          ),
          pontosRepository: pontos,
        );

        expect(await service.buscarMaisProximo(), isNull);
        expect(pontos.buscas, isEmpty);
      },
    );
  }

  test('erro ao obter a localização devolve null', () async {
    final service = SugestaoPontoService(
      localizacao: FakeLocalizacaoService(erro: Exception('timeout')),
      pontosRepository: FakePontosRepository(pontos: [pontoProximo]),
    );

    expect(await service.buscarMaisProximo(), isNull);
  });

  test('erro ao buscar os pontos devolve null', () async {
    final service = SugestaoPontoService(
      localizacao: FakeLocalizacaoService(resultado: _aqui),
      pontosRepository: FakePontosRepository(erro: Exception('sem rede')),
    );

    expect(await service.buscarMaisProximo(), isNull);
  });

  test('pede permissão só na primeira vez', () async {
    final localizacao = FakeLocalizacaoService(
      resultado: const LocalizacaoIndisponivel(MotivoSemLocalizacao.negada),
    );
    final service = SugestaoPontoService(
      localizacao: localizacao,
      pontosRepository: FakePontosRepository(),
    );

    await service.buscarMaisProximo();
    await service.buscarMaisProximo();
    await service.buscarMaisProximo();

    expect(localizacao.pedidos, [true, false, false]);
  });
}
