import '../../pesquisa/domain/tipo_ponto.dart';

class NovaSugestaoPonto {
  const NovaSugestaoPonto({
    required this.nome,
    this.descricao,
    required this.latitude,
    required this.longitude,
    required this.cidade,
    required this.estado,
    required this.tipo,
    this.fotoUrl,
  });

  final String nome;
  final String? descricao;
  final double latitude;
  final double longitude;
  final String cidade;
  final String estado;
  final TipoPonto tipo;
  final String? fotoUrl;

  Map<String, dynamic> toJson() {
    final descricaoLimpa = descricao?.trim() ?? '';
    return {
      'nome': nome.trim(),
      if (descricaoLimpa.isNotEmpty) 'descricao': descricaoLimpa,
      'latitude': latitude,
      'longitude': longitude,
      'cidade': cidade.trim(),
      'estado': estado.trim().toUpperCase(),
      'tipo': tipo.apiValue,
      'fotoUrl': ?fotoUrl,
    };
  }
}
