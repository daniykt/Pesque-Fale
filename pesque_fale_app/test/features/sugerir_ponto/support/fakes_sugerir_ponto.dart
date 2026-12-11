import 'dart:async';
import 'dart:typed_data';

import 'package:pesque_fale_app/features/clima/data/localizacao_service.dart';
import 'package:pesque_fale_app/features/feed/data/upload_publicacao_imagem_repository.dart';

class FakeUploadImagem implements UploadPublicacaoImagemRepository {
  final List<String> enviados = [];
  Object? erro;

  @override
  Future<String> upload(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) async {
    enviados.add(filename);
    final erro = this.erro;
    if (erro != null) throw erro;
    return 'https://res.cloudinary.com/teste/publicacoes/$filename';
  }
}

class FakeLocalizacao implements LocalizacaoService {
  FakeLocalizacao([
    this.resultado = const LocalizacaoObtida(latitude: -21.6, longitude: -48.3),
  ]);

  ResultadoLocalizacao resultado;
  Completer<void>? segurar;
  final List<bool> pedidos = [];
  final List<MotivoSemLocalizacao> configuracoesAbertas = [];

  @override
  Future<ResultadoLocalizacao> obter({required bool pedirPermissao}) async {
    pedidos.add(pedirPermissao);
    final segurar = this.segurar;
    if (segurar != null) await segurar.future;
    return resultado;
  }

  @override
  Future<void> abrirConfiguracoes(MotivoSemLocalizacao motivo) async {
    configuracoesAbertas.add(motivo);
  }
}
