import 'dart:async';

import 'package:pesque_fale_app/features/chat/data/compartilhar_repository.dart';
import 'package:pesque_fale_app/features/chat/data/conversas_repository.dart';
import 'package:pesque_fale_app/features/chat/domain/conversa.dart';
import 'package:pesque_fale_app/features/chat/providers/inbox_provider.dart';

import 'fake_realtime_manager.dart';

class FakeCompartilharRepository implements CompartilharRepository {
  final List<(String, String)> envios = [];
  Completer<void>? pendente;
  Object? erro;

  @override
  Future<void> enviarPublicacao({
    required String outroId,
    required String publicacaoId,
  }) async {
    envios.add((outroId, publicacaoId));
    if (pendente != null) await pendente!.future;
    if (erro != null) throw erro!;
  }
}

class FakeConversasRepository implements ConversasRepository {
  FakeConversasRepository({this.conversas = const [], this.falhar = false});

  List<Conversa> conversas;
  bool falhar;
  int chamadas = 0;

  @override
  Future<List<Conversa>> listar() async {
    chamadas++;
    if (falhar) throw Exception('erro');
    return conversas;
  }
}

Conversa conversaCom(
  String nome, {
  String? id,
  String? ultimaMensagem = 'Oi',
}) => Conversa(
  id: id ?? 'chat-$nome',
  outroId: 'user-$nome',
  outroNome: nome,
  outroUsername: nome.toLowerCase(),
  ultimaMensagem: ultimaMensagem,
  ultimaMensagemEm: ultimaMensagem == null ? null : DateTime(2026, 12, 1),
  naoLidas: 0,
  criadoEm: DateTime(2026, 11, 1),
);

Future<InboxProvider> inboxCarregada(FakeConversasRepository repo) async {
  final inbox = InboxProvider(
    repository: repo,
    realtime: FakeRealtimeManager(),
  );
  await inbox.carregar();
  return inbox;
}
