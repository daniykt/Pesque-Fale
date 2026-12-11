import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/push/domain/destino_push.dart';

void main() {
  final agora = DateTime(2026, 12, 11, 10);

  test('mensagem vira conversa com os dados do remetente', () {
    final destino = DestinoPush.deDados({
      'tipo': 'mensagem',
      'para': 'eu',
      'chatId': 'chat-1',
      'deId': 'ana',
      'de': 'Ana',
      'deUsername': 'ana_pesca',
      'deFoto': 'https://res.cloudinary.com/x/foto.jpg',
    }, agora: agora);

    expect(destino, isA<DestinoConversa>());
    final conversa = (destino! as DestinoConversa).conversa;
    expect(destino.para, 'eu');
    expect(conversa.id, 'chat-1');
    expect(conversa.outroId, 'ana');
    expect(conversa.outroNome, 'Ana');
    expect(conversa.outroUsername, 'ana_pesca');
    expect(conversa.outroFoto, 'https://res.cloudinary.com/x/foto.jpg');
    expect(conversa.naoLidas, 0);
    expect(conversa.criadoEm, agora);
  });

  test('mensagem sem nome, username e foto usa valores padrão', () {
    final destino = DestinoPush.deDados({
      'tipo': 'mensagem',
      'para': 'eu',
      'chatId': 'chat-1',
      'deId': 'ana',
      'deFoto': '  ',
    });

    final conversa = (destino! as DestinoConversa).conversa;
    expect(conversa.outroNome, 'Usuário');
    expect(conversa.outroUsername, '');
    expect(conversa.outroFoto, isNull);
  });

  test('comentário vira publicação', () {
    final destino = DestinoPush.deDados({
      'tipo': 'comentario',
      'para': 'eu',
      'deId': 'ana',
      'postId': 'post-1',
    });

    expect(destino, isA<DestinoPublicacao>());
    expect((destino! as DestinoPublicacao).postId, 'post-1');
  });

  test('novo seguidor vira perfil de quem seguiu', () {
    final destino = DestinoPush.deDados({
      'tipo': 'seguindo',
      'para': 'eu',
      'deId': 'ana',
    });

    expect(destino, isA<DestinoPerfil>());
    expect((destino! as DestinoPerfil).usuarioId, 'ana');
  });

  final invalidos = <String, Map<String, String>>{
    'sem para': {'tipo': 'seguindo', 'deId': 'ana'},
    'para vazio': {'tipo': 'seguindo', 'para': ' ', 'deId': 'ana'},
    'tipo desconhecido': {'tipo': 'curtida', 'para': 'eu', 'postId': 'p'},
    'sem tipo': {'para': 'eu', 'deId': 'ana'},
    'mensagem sem chatId': {'tipo': 'mensagem', 'para': 'eu', 'deId': 'ana'},
    'mensagem sem deId': {'tipo': 'mensagem', 'para': 'eu', 'chatId': 'c'},
    'comentário sem postId': {'tipo': 'comentario', 'para': 'eu'},
    'seguindo sem deId': {'tipo': 'seguindo', 'para': 'eu'},
  };
  invalidos.forEach((caso, dados) {
    test('$caso é ignorado', () {
      expect(DestinoPush.deDados(dados), isNull);
    });
  });
}
