import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/pesquisa/domain/tipo_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/nova_sugestao_ponto.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/status_sugestao.dart';
import 'package:pesque_fale_app/features/sugerir_ponto/domain/sugestao_ponto.dart';

void main() {
  group('SugestaoPonto.fromJson', () {
    test('lê a sugestão da fila com quem sugeriu', () {
      final sugestao = SugestaoPonto.fromJson({
        'id': 's1',
        'nome': 'Represa do Broa',
        'descricao': 'Tucunaré',
        'latitude': -22.1867,
        'longitude': -47,
        'cidade': 'Itirapina',
        'estado': 'SP',
        'tipo': 'represa',
        'fotoUrl': 'https://res.cloudinary.com/nuvem/image/upload/x.jpg',
        'status': 'pendente',
        'motivoRejeicao': null,
        'pontoId': null,
        'moderadoEm': null,
        'criadoEm': '2026-12-10T12:00:00.000Z',
        'sugeridoPor': {
          'id': 'u1',
          'nome': 'Bruno',
          'username': 'bruno',
          'fotoPerfil': null,
        },
      });

      expect(sugestao.id, 's1');
      expect(sugestao.latitude, -22.1867);
      expect(sugestao.longitude, -47.0);
      expect(sugestao.tipo, TipoPonto.represa);
      expect(sugestao.status, StatusSugestao.pendente);
      expect(sugestao.temFoto, isTrue);
      expect(sugestao.criadoEm, DateTime.utc(2026, 12, 10, 12));
      expect(sugestao.moderadoEm, isNull);
      expect(sugestao.sugeridoPor?.username, 'bruno');
    });

    test('lê a rejeitada com motivo e a aprovada com o ponto', () {
      final rejeitada = SugestaoPonto.fromJson({
        'id': 's2',
        'status': 'rejeitada',
        'motivoRejeicao': 'Já existe.',
        'moderadoEm': '2026-12-10T13:00:00.000Z',
      });
      final aprovada = SugestaoPonto.fromJson({
        'id': 's3',
        'status': 'aprovada',
        'pontoId': 'p9',
      });

      expect(rejeitada.status, StatusSugestao.rejeitada);
      expect(rejeitada.status.label, 'Não aprovada');
      expect(rejeitada.motivoRejeicao, 'Já existe.');
      expect(rejeitada.moderadoEm, isNotNull);
      expect(aprovada.status, StatusSugestao.aprovada);
      expect(aprovada.pontoId, 'p9');
    });

    test('sem quem sugeriu (minhas sugestões) e sem foto', () {
      final sugestao = SugestaoPonto.fromJson({'id': 's4', 'fotoUrl': null});

      expect(sugestao.sugeridoPor, isNull);
      expect(sugestao.temFoto, isFalse);
      expect(sugestao.status, StatusSugestao.pendente);
    });
  });

  test('status desconhecido vira pendente', () {
    expect(StatusSugestao.fromApi('outro'), StatusSugestao.pendente);
    expect(StatusSugestao.fromApi(null), StatusSugestao.pendente);
    expect(StatusSugestao.pendente.label, 'Em análise');
  });

  group('NovaSugestaoPonto.toJson', () {
    test('limpa os textos, põe a UF em maiúsculas e manda o tipo da API', () {
      const nova = NovaSugestaoPonto(
        nome: '  Prainha  ',
        descricao: '  Boa  ',
        latitude: -21.6,
        longitude: -48.3,
        cidade: ' Matão ',
        estado: ' sp ',
        tipo: TipoPonto.rio,
        fotoUrl: 'https://res.cloudinary.com/nuvem/image/upload/x.jpg',
      );

      expect(nova.toJson(), {
        'nome': 'Prainha',
        'descricao': 'Boa',
        'latitude': -21.6,
        'longitude': -48.3,
        'cidade': 'Matão',
        'estado': 'SP',
        'tipo': 'rio',
        'fotoUrl': 'https://res.cloudinary.com/nuvem/image/upload/x.jpg',
      });
    });

    test('omite descrição vazia e foto ausente', () {
      const nova = NovaSugestaoPonto(
        nome: 'Prainha',
        descricao: '   ',
        latitude: 0,
        longitude: 0,
        cidade: 'Matão',
        estado: 'SP',
        tipo: TipoPonto.lago,
      );

      final json = nova.toJson();
      expect(json.containsKey('descricao'), isFalse);
      expect(json.containsKey('fotoUrl'), isFalse);
    });
  });
}
