import 'package:flutter_test/flutter_test.dart';
import 'package:pesque_fale_app/features/ponto_detalhe/domain/app_mapas.dart';

void main() {
  test('Google Maps abre a rota até as coordenadas do ponto', () {
    expect(
      AppMapas.googleMaps.rotaAte(-21.603612, -48.365871).toString(),
      'https://www.google.com/maps/dir/?api=1&destination=-21.603612,-48.365871',
    );
  });

  test('Waze abre a navegação até as coordenadas do ponto', () {
    expect(
      AppMapas.waze.rotaAte(-21.603612, -48.365871).toString(),
      'https://waze.com/ul?ll=-21.603612,-48.365871&navigate=yes',
    );
  });

  test('coordenadas saem com 6 casas e ponto decimal', () {
    final uri = AppMapas.waze.rotaAte(-21.5, -48.12345678);

    expect(uri.queryParameters['ll'], '-21.500000,-48.123457');
  });

  test('os links são https', () {
    for (final app in AppMapas.values) {
      expect(app.rotaAte(0, 0).scheme, 'https');
    }
  });

  test('nomes mostrados na tela', () {
    expect(AppMapas.googleMaps.nome, 'Google Maps');
    expect(AppMapas.waze.nome, 'Waze');
  });
}
