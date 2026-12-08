import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/chat/domain/mensagem.dart';

void main() {
  group('Mensagem.fromJson', () {
    test('mapeia status "enviado" corretamente', () {
      final mensagem = Mensagem.fromJson({
        'id': 'm1',
        'chatId': 'u1_u2',
        'userId': 'u1',
        'nome': 'Ana',
        'texto': 'Oi',
        'status': 'enviado',
        'criadoEm': '2026-05-28T09:50:00Z',
      });

      expect(mensagem.status, StatusMensagem.enviado);
      expect(mensagem.texto, 'Oi');
    });

    test('mapeia status "visto" corretamente', () {
      final mensagem = Mensagem.fromJson({
        'id': 'm1',
        'chatId': 'u1_u2',
        'userId': 'u1',
        'nome': 'Ana',
        'texto': 'Oi',
        'status': 'visto',
        'criadoEm': '2026-05-28T09:50:00Z',
      });

      expect(mensagem.status, StatusMensagem.visto);
    });

    Map<String, dynamic> json({
      Object? tipo,
      Object? publicacao,
      Object? imagem,
    }) => {
      'id': 'm1',
      'chatId': 'u1_u2',
      'userId': 'u1',
      'nome': 'Ana',
      'texto': 'Compartilhou uma publicação',
      'status': 'enviado',
      'criadoEm': '2026-12-07T12:00:00Z',
      'tipo': ?tipo,
      'publicacao': ?publicacao,
      'imagem': ?imagem,
    };

    test('tipo imagem traz a url e as dimensões da foto', () {
      final mensagem = Mensagem.fromJson(
        json(
          tipo: 'imagem',
          imagem: {
            'url': 'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
            'largura': 1200,
            'altura': 900,
          },
        ),
      );

      expect(mensagem.tipo, TipoMensagem.imagem);
      expect(mensagem.publicacao, isNull);
      final imagem = mensagem.imagem!;
      expect(
        imagem.url,
        'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
      );
      expect(imagem.largura, 1200);
      expect(imagem.altura, 900);
      expect(imagem.proporcao, 1200 / 900);
    });

    test('imagem sem dimensões não tem proporção', () {
      final mensagem = Mensagem.fromJson(
        json(
          tipo: 'imagem',
          imagem: {'url': 'https://res.cloudinary.com/demo/image/upload/a.jpg'},
        ),
      );

      expect(mensagem.imagem!.proporcao, isNull);
    });

    test('tipo imagem sem a url da foto fica com imagem null', () {
      expect(Mensagem.fromJson(json(tipo: 'imagem')).imagem, isNull);
      expect(
        Mensagem.fromJson(json(tipo: 'imagem', imagem: {'largura': 10})).imagem,
        isNull,
      );
    });

    test('imagem em mensagem de outro tipo é ignorada', () {
      final mensagem = Mensagem.fromJson(
        json(tipo: 'texto', imagem: {'url': 'https://exemplo.com/a.jpg'}),
      );

      expect(mensagem.tipo, TipoMensagem.texto);
      expect(mensagem.imagem, isNull);
    });

    test(
      'JSON sem tipo nem publicacao (API ou mensagem antigas) vira texto',
      () {
        final mensagem = Mensagem.fromJson(json());

        expect(mensagem.tipo, TipoMensagem.texto);
        expect(mensagem.publicacao, isNull);
        expect(mensagem.texto, 'Compartilhou uma publicação');
      },
    );

    test('tipo publicacao traz a publicação compartilhada', () {
      final mensagem = Mensagem.fromJson(
        json(
          tipo: 'publicacao',
          publicacao: {
            'id': 'pub-1',
            'imagemUrl': 'https://res.cloudinary.com/demo/image/upload/pub.jpg',
            'descricao': 'Tucunaré na represa',
            'autor': {
              'id': 'u3',
              'nome': 'Carlos',
              'username': 'carlos_pesca',
              'fotoUrl': null,
            },
          },
        ),
      );

      expect(mensagem.tipo, TipoMensagem.publicacao);
      final publicacao = mensagem.publicacao!;
      expect(publicacao.id, 'pub-1');
      expect(
        publicacao.imagemUrl,
        'https://res.cloudinary.com/demo/image/upload/pub.jpg',
      );
      expect(publicacao.descricao, 'Tucunaré na represa');
      expect(publicacao.autorNome, 'Carlos');
    });

    test('publicação excluída: tipo publicacao com publicacao null', () {
      final mensagem = Mensagem.fromJson(json(tipo: 'publicacao'));

      expect(mensagem.tipo, TipoMensagem.publicacao);
      expect(mensagem.publicacao, isNull);
    });

    test('tipo desconhecido vira texto e ignora a publicacao', () {
      final mensagem = Mensagem.fromJson(
        json(tipo: 'audio', publicacao: {'id': 'pub-1'}),
      );

      expect(mensagem.tipo, TipoMensagem.texto);
      expect(mensagem.publicacao, isNull);
    });

    test('publicação sem descrição, sem foto e sem autor não quebra', () {
      final mensagem = Mensagem.fromJson(
        json(tipo: 'publicacao', publicacao: {'id': 'pub-1'}),
      );

      final publicacao = mensagem.publicacao!;
      expect(publicacao.imagemUrl, isNull);
      expect(publicacao.descricao, isNull);
      expect(publicacao.autorNome, '');
    });
  });

  group('Mensagem.copyWith', () {
    final base = Mensagem(
      id: 'm1',
      chatId: 'u1_u2',
      userId: 'u1',
      nome: 'Ana',
      texto: 'Oi',
      status: StatusMensagem.enviado,
      criadoEm: DateTime(2026, 5, 28, 9, 50),
    );

    test('atualiza apenas o status, preservando o resto', () {
      final atualizado = base.copyWith(status: StatusMensagem.visto);

      expect(atualizado.status, StatusMensagem.visto);
      expect(atualizado.id, base.id);
      expect(atualizado.texto, base.texto);
    });

    test('preserva o tipo e a publicação compartilhada', () {
      const publicacao = PublicacaoCompartilhada(
        id: 'pub-1',
        autorNome: 'Carlos',
      );
      final compartilhada = Mensagem(
        id: 'm2',
        chatId: 'u1_u2',
        userId: 'u1',
        nome: 'Ana',
        texto: 'Compartilhou uma publicação',
        status: StatusMensagem.enviado,
        criadoEm: DateTime(2026, 12, 7),
        tipo: TipoMensagem.publicacao,
        publicacao: publicacao,
      );

      final vista = compartilhada.copyWith(status: StatusMensagem.visto);

      expect(vista.tipo, TipoMensagem.publicacao);
      expect(vista.publicacao, same(publicacao));
    });

    test('preserva a imagem ao mudar o status', () {
      const imagem = ImagemMensagem(
        url: 'https://res.cloudinary.com/demo/image/upload/chat/abc.jpg',
        largura: 1200,
        altura: 900,
      );
      final foto = Mensagem(
        id: 'm3',
        chatId: 'u1_u2',
        userId: 'u1',
        nome: 'Ana',
        texto: 'Enviou uma foto',
        status: StatusMensagem.enviado,
        criadoEm: DateTime(2026, 12, 8),
        tipo: TipoMensagem.imagem,
        imagem: imagem,
      );

      final vista = foto.copyWith(status: StatusMensagem.visto);

      expect(vista.tipo, TipoMensagem.imagem);
      expect(vista.imagem, same(imagem));
    });
  });
}
