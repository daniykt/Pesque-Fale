import '../../pesquisa/domain/tipo_ponto.dart';
import '../../pesquisa/domain/usuario_resumo.dart';
import 'status_sugestao.dart';

class SugestaoPonto {
  const SugestaoPonto({
    required this.id,
    required this.nome,
    this.descricao,
    required this.latitude,
    required this.longitude,
    required this.cidade,
    required this.estado,
    required this.tipo,
    this.fotoUrl,
    this.status = StatusSugestao.pendente,
    this.motivoRejeicao,
    this.pontoId,
    this.moderadoEm,
    this.criadoEm,
    this.sugeridoPor,
  });

  final String id;
  final String nome;
  final String? descricao;
  final double latitude;
  final double longitude;
  final String cidade;
  final String estado;
  final TipoPonto tipo;
  final String? fotoUrl;
  final StatusSugestao status;
  final String? motivoRejeicao;
  final String? pontoId;
  final DateTime? moderadoEm;
  final DateTime? criadoEm;
  final UsuarioResumo? sugeridoPor;

  bool get temFoto => fotoUrl != null && fotoUrl!.isNotEmpty;

  factory SugestaoPonto.fromJson(Map<String, dynamic> json) {
    final autor = json['sugeridoPor'];
    return SugestaoPonto(
      id: json['id']?.toString() ?? '',
      nome: json['nome']?.toString() ?? '',
      descricao: json['descricao'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      cidade: json['cidade']?.toString() ?? '',
      estado: json['estado']?.toString() ?? '',
      tipo: TipoPonto.fromApi(json['tipo'] as String?) ?? TipoPonto.pesqueiro,
      fotoUrl: json['fotoUrl'] as String?,
      status: StatusSugestao.fromApi(json['status'] as String?),
      motivoRejeicao: json['motivoRejeicao'] as String?,
      pontoId: json['pontoId'] as String?,
      moderadoEm: DateTime.tryParse(json['moderadoEm']?.toString() ?? ''),
      criadoEm: DateTime.tryParse(json['criadoEm']?.toString() ?? ''),
      sugeridoPor: autor is Map<String, dynamic>
          ? UsuarioResumo.fromJson(autor)
          : null,
    );
  }
}
