import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';

class MapaPino extends StatelessWidget {
  const MapaPino({
    super.key,
    required this.latitude,
    required this.longitude,
    this.altura = 160,
  });

  final double latitude;
  final double longitude;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final ponto = LatLng(latitude, longitude);

    return Semantics(
      label: 'Mapa com o local sugerido',
      child: ClipRRect(
        borderRadius: AppRadius.mdRadius,
        child: SizedBox(
          height: altura,
          child: FlutterMap(
            options: MapOptions(
              initialCenter: ponto,
              initialZoom: 14,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pesqueefale.app',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: ponto,
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on,
                      size: 40,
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
    );
  }
}
