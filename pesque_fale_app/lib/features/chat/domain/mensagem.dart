enum StatusMensagem { enviado, visto }

enum TipoMensagem { texto, publicacao, imagem }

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

class ImagemMensagem {
  const ImagemMensagem({required this.url, this.largura, this.altura});

  final String url;
  final int? largura;
  final int? altura;

  double? get proporcao {
    final largura = this.largura;
    final altura = this.altura;
    if (largura == null || altura == null || largura <= 0 || altura <= 0) {
      return null;
    }
    return largura / altura;
  }

  factory ImagemMensagem.fromJson(Map<String, dynamic> json) {
    return ImagemMensagem(
      url: json['url'] as String,
      largura: (json['largura'] as num?)?.toInt(),
      altura: (json['altura'] as num?)?.toInt(),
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
    this.imagem,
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
  final ImagemMensagem? imagem;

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
      imagem: imagem,
    );
  }

  factory Mensagem.fromJson(Map<String, dynamic> json) {
    final tipo = switch (json['tipo']) {
      'publicacao' => TipoMensagem.publicacao,
      'imagem' => TipoMensagem.imagem,
      _ => TipoMensagem.texto,
    };
    final publicacao = json['publicacao'];
    final imagem = json['imagem'];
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
      imagem:
          tipo == TipoMensagem.imagem &&
              imagem is Map &&
              imagem['url'] is String
          ? ImagemMensagem.fromJson(Map<String, dynamic>.from(imagem))
          : null,
    );
  }
}
