class AssinaturaVideo {
  const AssinaturaVideo({
    required this.uploadUrl,
    required this.campos,
    required this.publicId,
    required this.expiraEm,
    required this.reduzidoNoUpload,
    required this.duracaoMaxima,
    required this.tamanhoMaximo,
  });

  static const margemValidade = Duration(minutes: 5);

  final String uploadUrl;
  final Map<String, String> campos;
  final String publicId;
  final DateTime expiraEm;
  final bool reduzidoNoUpload;
  final int duracaoMaxima;
  final int tamanhoMaximo;

  bool validaEm(DateTime agora) =>
      expiraEm.subtract(margemValidade).isAfter(agora);

  factory AssinaturaVideo.fromJson(Map<String, dynamic> json) {
    final campos = json['campos'];
    final expiraEm = DateTime.tryParse(json['expiraEm']?.toString() ?? '');
    final uploadUrl = json['uploadUrl']?.toString() ?? '';
    if (campos is! Map || expiraEm == null || uploadUrl.isEmpty) {
      throw const FormatException('Assinatura de vídeo incompleta.');
    }
    return AssinaturaVideo(
      uploadUrl: uploadUrl,
      campos: {
        for (final e in campos.entries) e.key.toString(): e.value.toString(),
      },
      publicId: json['publicId']?.toString() ?? '',
      expiraEm: expiraEm,
      reduzidoNoUpload: json['reduzidoNoUpload'] as bool? ?? false,
      duracaoMaxima: (json['duracaoMaxima'] as num?)?.toInt() ?? 30,
      tamanhoMaximo: (json['tamanhoMaximo'] as num?)?.toInt() ?? 104857600,
    );
  }
}
