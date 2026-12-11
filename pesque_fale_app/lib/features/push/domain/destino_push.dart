import '../../chat/domain/conversa.dart';

sealed class DestinoPush {
  const DestinoPush({required this.para});

  final String para;

  static DestinoPush? deDados(Map<String, String> dados, {DateTime? agora}) {
    final para = _texto(dados['para']);
    if (para == null) return null;
    final deId = _texto(dados['deId']);
    switch (dados['tipo']) {
      case 'mensagem':
        final chatId = _texto(dados['chatId']);
        if (chatId == null || deId == null) return null;
        return DestinoConversa(
          para: para,
          conversa: Conversa(
            id: chatId,
            outroId: deId,
            outroNome: _texto(dados['de']) ?? 'Usuário',
            outroUsername: _texto(dados['deUsername']) ?? '',
            outroFoto: _texto(dados['deFoto']),
            naoLidas: 0,
            criadoEm: agora ?? DateTime.now(),
          ),
        );
      case 'comentario':
        final postId = _texto(dados['postId']);
        if (postId == null) return null;
        return DestinoPublicacao(para: para, postId: postId);
      case 'seguindo':
        if (deId == null) return null;
        return DestinoPerfil(para: para, usuarioId: deId);
    }
    return null;
  }

  static String? _texto(String? valor) {
    final limpo = valor?.trim();
    return limpo == null || limpo.isEmpty ? null : limpo;
  }
}

class DestinoConversa extends DestinoPush {
  const DestinoConversa({required super.para, required this.conversa});

  final Conversa conversa;
}

class DestinoPublicacao extends DestinoPush {
  const DestinoPublicacao({required super.para, required this.postId});

  final String postId;
}

class DestinoPerfil extends DestinoPush {
  const DestinoPerfil({required super.para, required this.usuarioId});

  final String usuarioId;
}
