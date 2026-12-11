import 'package:flutter/material.dart';

import '../../../core/router/rota_detalhe_publicacao.dart';
import '../domain/destino_push.dart';

void abrirDestinoPush(NavigatorState navigator, DestinoPush destino) {
  navigator.popUntil(
    (route) => route.settings.name == '/home' || route.isFirst,
  );
  switch (destino) {
    case DestinoConversa(:final conversa):
      navigator.pushNamed('/chat/conversa', arguments: conversa);
    case DestinoPublicacao(:final postId):
      navigator.pushNamed(rotaDetalhePublicacaoNome, arguments: postId);
    case DestinoPerfil(:final usuarioId):
      navigator.pushNamed('/perfil', arguments: usuarioId);
  }
}
