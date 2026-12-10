class ContatoMutuo {
  const ContatoMutuo({
    required this.id,
    required this.nome,
    this.username,
    this.fotoPerfil,
  });

  final String id;
  final String nome;
  final String? username;
  final String? fotoPerfil;

  factory ContatoMutuo.fromJson(Map<String, dynamic> json) {
    return ContatoMutuo(
      id: json['id'] as String,
      nome: json['nome'] as String,
      username: json['username'] as String?,
      fotoPerfil: json['fotoPerfil'] as String?,
    );
  }
}

class PaginaMutuos {
  const PaginaMutuos({required this.itens, required this.total});

  final List<ContatoMutuo> itens;
  final int total;
}
