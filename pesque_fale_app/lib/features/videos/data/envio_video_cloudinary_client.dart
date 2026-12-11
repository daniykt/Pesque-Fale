import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/arquivo_video.dart';
import '../domain/assinatura_video.dart';
import 'videos_exceptions.dart';

class EnvioVideoCloudinaryClient {
  EnvioVideoCloudinaryClient({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const _timeout = Duration(minutes: 10);

  Future<String> enviar(
    ArquivoVideo arquivo,
    AssinaturaVideo assinatura, {
    void Function(double progresso)? aoProgredir,
    Future<void>? cancelamento,
  }) async {
    var cancelado = false;
    unawaited(cancelamento?.whenComplete(() => cancelado = true));

    final multipart =
        http.MultipartRequest('POST', Uri.parse(assinatura.uploadUrl))
          ..fields.addAll(assinatura.campos)
          ..files.add(
            http.MultipartFile(
              'file',
              arquivo.abrir(),
              arquivo.tamanho,
              filename: arquivo.nome,
            ),
          );
    final request = _EnvioComProgresso(multipart, aoProgredir, cancelamento);

    http.Response response;
    try {
      final streamed = await _client.send(request).timeout(_timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      if (cancelado) throw const EnvioVideoCanceladoException();
      throw const SemConexaoVideosException();
    } on SocketException {
      if (cancelado) throw const EnvioVideoCanceladoException();
      throw const SemConexaoVideosException();
    } on http.ClientException {
      if (cancelado) throw const EnvioVideoCanceladoException();
      throw const SemConexaoVideosException();
    }
    if (cancelado) throw const EnvioVideoCanceladoException();

    Map<String, dynamic> json;
    try {
      final decodificado = response.body.isEmpty
          ? null
          : jsonDecode(response.body);
      json = decodificado is Map<String, dynamic> ? decodificado : const {};
    } on FormatException {
      json = const {};
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final url = json['secure_url'];
      if (url is String && url.startsWith('https://')) return url;
      throw const VideosException('Não foi possível enviar o vídeo.');
    }

    final erro = json['error'];
    final mensagem = erro is Map ? erro['message']?.toString() ?? '' : '';
    if (mensagem.toLowerCase().contains('stale request')) {
      throw const AssinaturaVideoExpiradaException();
    }
    if (response.statusCode >= 400 && response.statusCode < 500) {
      throw const VideoRecusadoException(
        'Não foi possível enviar este vídeo. '
        'Escolha um vídeo MP4, MOV ou WEBM de até 100 MB.',
      );
    }
    throw const VideosException(
      'Não foi possível enviar o vídeo. Tente de novo.',
    );
  }
}

class _EnvioComProgresso extends http.BaseRequest with http.Abortable {
  _EnvioComProgresso(this._multipart, this._aoProgredir, this.abortTrigger)
    : super(_multipart.method, _multipart.url) {
    contentLength = _multipart.contentLength;
  }

  final http.MultipartRequest _multipart;
  final void Function(double progresso)? _aoProgredir;

  @override
  final Future<void>? abortTrigger;

  @override
  http.ByteStream finalize() {
    final corpo = _multipart.finalize();
    headers.addAll(_multipart.headers);
    super.finalize();
    final total = contentLength ?? 0;
    var enviados = 0;
    return http.ByteStream(
      corpo.map((pedaco) {
        enviados += pedaco.length;
        _aoProgredir?.call(total == 0 ? 1 : (enviados / total).clamp(0, 1));
        return pedaco;
      }),
    );
  }
}
