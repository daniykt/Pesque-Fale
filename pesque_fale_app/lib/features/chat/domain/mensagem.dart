enum StatusMensagem { enviado, visto }

enum TipoMensagem { texto, publicacao }

class PublicacaoCompartilhada {
  const PublicacaoCompartilhada({
    required this.id,
    required this.autorNome,
    this.imagemUrl,
    this.descricao,
  });

  final String id;
  final String autorNome;
  final String? imagemUrl;
  final String? descricao;

  factory PublicacaoCompartilhada.fromJson(Map<String, dynamic> json) {
    final autor = json['autor'] is Map
        ? Map<String, dynamic>.from(json['autor'] as Map)
        : const <String, dynamic>{};
    return PublicacaoCompartilhada(
      id: json['id'] as String,
      autorNome: autor['nome'] as String? ?? '',
      imagemUrl: json['imagemUrl'] as String?,
      descricao: json['descricao'] as String?,
    );
  }
}

class Mensagem {
  const Mensagem({
    required this.id,
    required this.chatId,
    required this.userId,
    required this.nome,
    required this.texto,
    required this.status,
    required this.criadoEm,
    this.tipo = TipoMensagem.texto,
    this.publicacao,
  });

  final String id;
  final String chatId;
  final String userId;
  final String nome;
  final String texto;
  final StatusMensagem status;
  final DateTime criadoEm;
  final TipoMensagem tipo;
  final PublicacaoCompartilhada? publicacao;

  Mensagem copyWith({StatusMensagem? status}) {
    return Mensagem(
      id: id,
      chatId: chatId,
      userId: userId,
      nome: nome,
      texto: texto,
      status: status ?? this.status,
      criadoEm: criadoEm,
      tipo: tipo,
      publicacao: publicacao,
    );
  }

  factory Mensagem.fromJson(Map<String, dynamic> json) {
    final tipo = json['tipo'] == 'publicacao'
        ? TipoMensagem.publicacao
        : TipoMensagem.texto;
    final publicacao = json['publicacao'];
    return Mensagem(
      id: json['id'] as String,
      chatId: json['chatId'] as String,
      userId: json['userId'] as String,
      nome: json['nome'] as String,
      texto: json['texto'] as String,
      status: (json['status'] as String) == 'visto'
          ? StatusMensagem.visto
          : StatusMensagem.enviado,
      criadoEm: DateTime.parse(json['criadoEm'] as String).toLocal(),
      tipo: tipo,
      publicacao: tipo == TipoMensagem.publicacao && publicacao is Map
          ? PublicacaoCompartilhada.fromJson(
              Map<String, dynamic>.from(publicacao),
            )
          : null,
    );
  }
}
