import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../shared/utils/upload_imagem_validator.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/crop_imagem/crop_imagem_helper.dart';
import '../../../../shared/widgets/crop_imagem/origem_imagem_sheet.dart';
import '../../data/conversas_exceptions.dart';
import 'previa_foto_page.dart';

typedef FotoEscolhida = ({Uint8List bytes, String nomeArquivo});

class EscolherFotoChat {
  EscolherFotoChat._();

  static const qualidade = 85;
  static const ladoMaximo = 1600.0;

  static Future<FotoEscolhida?> escolher(BuildContext context) async {
    final origem = kIsWeb
        ? ImageSource.gallery
        : await OrigemImagemSheet.show(context);
    if (origem == null || !context.mounted) return null;

    final arquivo = await CropImagemHelper.escolherArquivo(
      context,
      origem,
      qualidade: qualidade,
      ladoMaximo: ladoMaximo,
    );
    if (arquivo == null || !context.mounted) return null;

    if (!UploadImagemValidator.formatoValido(arquivo)) {
      AppSnackbar.showError(
        context,
        const FormatoFotoNaoSuportadoException().message,
      );
      return null;
    }
    final tamanhoOk = await UploadImagemValidator.tamanhoValido(arquivo);
    if (!context.mounted) return null;
    if (!tamanhoOk) {
      AppSnackbar.showError(context, const FotoGrandeDemaisException().message);
      return null;
    }

    final bytes = await arquivo.readAsBytes();
    if (!context.mounted) return null;
    final enviar = await PreviaFotoPage.abrir(context, bytes);
    if (!enviar) return null;
    return (bytes: bytes, nomeArquivo: arquivo.name);
  }
}
