import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

const _centroBrasil = LatLng(-15.7801, -47.9292);

class CampoLocalMapa extends StatefulWidget {
  const CampoLocalMapa({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.buscandoLocalizacao,
    required this.onMarcar,
    required this.onUsarMinhaLocalizacao,
    this.erro,
  });

  final double? latitude;
  final double? longitude;
  final bool buscandoLocalizacao;
  final void Function(double latitude, double longitude) onMarcar;
  final VoidCallback onUsarMinhaLocalizacao;
  final String? erro;

  @override
  State<CampoLocalMapa> createState() => _CampoLocalMapaState();
}

class _CampoLocalMapaState extends State<CampoLocalMapa> {
  final MapController _mapController = MapController();
  LatLng? _ultimoToque;

  LatLng? get _marcado {
    final lat = widget.latitude;
    final lng = widget.longitude;
    return lat == null || lng == null ? null : LatLng(lat, lng);
  }

  @override
  void didUpdateWidget(CampoLocalMapa antigo) {
    super.didUpdateWidget(antigo);
    final marcado = _marcado;
    final mudou =
        widget.latitude != antigo.latitude ||
        widget.longitude != antigo.longitude;
    if (marcado != null && mudou && marcado != _ultimoToque) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mapController.move(marcado, 15);
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _tocar(LatLng ponto) {
    _ultimoToque = ponto;
    widget.onMarcar(ponto.latitude, ponto.longitude);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final marcado = _marcado;
    final erro = widget.erro;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Toque no mapa para marcar onde fica o local.',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          height: 260,
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdRadius,
            border: Border.all(
              color: erro != null ? colors.danger : colors.border,
              width: erro != null ? 2 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.mdRadius,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: marcado ?? _centroBrasil,
                initialZoom: marcado != null ? 15 : 4,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onTap: (_, ponto) => _tocar(ponto),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.pesqueefale.app',
                ),
                if (marcado != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: marcado,
                        width: 48,
                        height: 48,
                        alignment: Alignment.topCenter,
                        child: Icon(
                          Icons.location_on,
                          size: 48,
                          color: colors.danger,
                        ),
                      ),
                    ],
                  ),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  attributions: [
                    TextSourceAttribution(
                      '© OpenStreetMap contributors',
                      onTap: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (erro != null)
          Text(erro, style: textTheme.bodySmall?.copyWith(color: colors.danger))
        else
          Text(
            marcado == null
                ? 'Nenhum local marcado ainda.'
                : 'Local marcado. Toque em outro lugar do mapa para mudar.',
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: widget.buscandoLocalizacao
                ? null
                : widget.onUsarMinhaLocalizacao,
            icon: widget.buscandoLocalizacao
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              widget.buscandoLocalizacao
                  ? 'Buscando sua localização...'
                  : 'Usar minha localização',
            ),
          ),
        ),
      ],
    );
  }
}
