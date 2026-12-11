enum AppMapas {
  googleMaps('Google Maps'),
  waze('Waze');

  const AppMapas(this.nome);

  final String nome;

  Uri rotaAte(double latitude, double longitude) {
    final destino =
        '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
    return switch (this) {
      AppMapas.googleMaps => Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$destino',
      ),
      AppMapas.waze => Uri.parse(
        'https://waze.com/ul?ll=$destino&navigate=yes',
      ),
    };
  }
}
