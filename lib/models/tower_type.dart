enum TowerType {
  guyed('Guyed', 'Guyed'),
  selfSupport('Self-support', 'Self support'),
  monopole('Monopole', 'Monopole'),
  rooftop('Rooftop', 'Rooftop');

  /// Label shown in the app and in the report.
  final String label;

  /// Label used in the document name ("... - Self support - Medesa").
  final String fileLabel;
  const TowerType(this.label, this.fileLabel);

  bool get hasStructure => this != TowerType.rooftop;
  bool get hasLighting => this != TowerType.rooftop;
  bool get hasVerticality => this != TowerType.rooftop;
  bool get hasTwist => this == TowerType.guyed || this == TowerType.selfSupport;
  bool get hasGuyTension => this == TowerType.guyed;
  bool get hasMeasurements => hasVerticality;
  bool get usesDiameter => this == TowerType.monopole;

  String get loadingTitle => this == TowerType.rooftop ? 'Rooftop loading' : 'Tower loading';

  static TowerType fromName(String n) =>
      TowerType.values.firstWhere((t) => t.name == n, orElse: () => TowerType.guyed);
}
