import 'package:flutter/material.dart';

import '../../providers/nova_publicacao_provider.dart';

class SeletorTipoMidia extends StatelessWidget {
  const SeletorTipoMidia({
    super.key,
    required this.tipo,
    required this.onChanged,
    this.habilitado = true,
  });

  final TipoMidia tipo;
  final ValueChanged<TipoMidia> onChanged;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<TipoMidia>(
        segments: const [
          ButtonSegment(
            value: TipoMidia.foto,
            icon: Icon(Icons.photo_outlined),
            label: Text('Foto'),
          ),
          ButtonSegment(
            value: TipoMidia.video,
            icon: Icon(Icons.videocam_outlined),
            label: Text('Vídeo'),
          ),
        ],
        selected: {tipo},
        showSelectedIcon: false,
        onSelectionChanged: habilitado ? (s) => onChanged(s.first) : null,
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, 48)),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}
