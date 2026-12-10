enum MapBackend {
  openStreetMap('OpenStreetMap'),
  google('Google Maps');

  const MapBackend(this.label);

  final String label;

  static MapBackend fromName(String? name) => MapBackend.values.firstWhere(
        (backend) => backend.name == name,
        orElse: () => MapBackend.openStreetMap,
      );
}
