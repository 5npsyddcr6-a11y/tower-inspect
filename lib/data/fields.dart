import '../models/tower_type.dart';

enum FieldKind { text, multiline, date, number, yesNo, choice }

class FieldDef {
  final String key;
  final String label;
  final FieldKind kind;
  final List<String> choices;
  final Set<TowerType>? only;
  final String hint;
  final String suffix;
  const FieldDef(this.key, this.label,
      {this.kind = FieldKind.text, this.choices = const [], this.only, this.hint = '', this.suffix = ''});
  bool appliesTo(TowerType t) => only == null || only!.contains(t);
}

class FieldGroup {
  final String title;
  final List<FieldDef> fields;
  final Set<TowerType>? only;
  const FieldGroup(this.title, this.fields, {this.only});
  bool appliesTo(TowerType t) => only == null || only!.contains(t);
}

const _towers = {TowerType.guyed, TowerType.selfSupport, TowerType.monopole};
const _lattice = {TowerType.guyed, TowerType.selfSupport};

const projectGroup = FieldGroup('Project', [
  FieldDef('projectNo', 'Project no.', hint: '8268003'),
  FieldDef('client', 'Client', hint: 'Terrion / TELUS'),
  FieldDef('reportYear', 'Inspection year', kind: FieldKind.number, hint: '2026'),
  FieldDef('reportDate', 'Report date', kind: FieldKind.date),
  FieldDef('preparedBy', 'Prepared by', hint: 'Name, tech.'),
  FieldDef('approvedBy', 'Approved by', hint: 'Name, P. Eng.'),
  FieldDef('approvedByLicence', 'Engineer licence', hint: 'n° APEGA 000000'),
]);

const inspectionGroup = FieldGroup('Inspection', [
  FieldDef('inspectionDate', 'Inspection date', kind: FieldKind.date),
  FieldDef('inspectors', 'Inspectors', kind: FieldKind.multiline, hint: 'One per line'),
  FieldDef('temperature', 'Temperature', kind: FieldKind.number, suffix: '°C'),
  FieldDef('windSpeed', 'Wind speed', kind: FieldKind.number, suffix: 'km/h'),
  FieldDef('windDirection', 'Wind direction', kind: FieldKind.choice, choices: [
    'North', 'North-East', 'East', 'South-East', 'South', 'South-West', 'West', 'North-West', 'Calm'
  ]),
  FieldDef('weather', 'Weather condition',
      kind: FieldKind.choice, choices: ['Sunny', 'Mixed sky', 'Cloudy', 'Rain', 'Snow', 'Fog']),
]);

const siteGroup = FieldGroup('Site coordinates', [
  FieldDef('siteCode', 'Site code', hint: 'AB001028'),
  FieldDef('siteName', 'Site name', hint: 'Ralston'),
  FieldDef('address', 'Site address', kind: FieldKind.multiline),
  FieldDef('latitude', 'Latitude'),
  FieldDef('longitude', 'Longitude'),
  FieldDef('elevationMsl', 'Elevation (MSL)', suffix: 'm'),
]);

const structureGroup = FieldGroup('Structure', [
  FieldDef('manufacturer', 'Manufacturer'),
  FieldDef('constructionYear', 'Construction year'),
  FieldDef('structureHeight', 'Structure height', kind: FieldKind.number, suffix: 'm'),
  FieldDef('crossSection', 'Cross section', kind: FieldKind.choice, choices: ['Triangular', 'Square', 'Circular', 'Polygonal']),
  FieldDef('constructionType', 'Construction type',
      kind: FieldKind.choice, choices: ['Bolted', 'Welded', 'Bolted flanges', 'Slip joint']),
  FieldDef('topWidth', 'Top width (g/g)', kind: FieldKind.number, suffix: 'mm', only: _lattice),
  FieldDef('bottomWidth', 'Bottom width (g/g)', kind: FieldKind.number, suffix: 'mm', only: _lattice),
  FieldDef('topDiameter', 'Top diameter', kind: FieldKind.number, suffix: 'mm', only: {TowerType.monopole}),
  FieldDef('bottomDiameter', 'Bottom diameter', kind: FieldKind.number, suffix: 'mm', only: {TowerType.monopole}),
  FieldDef('antiClimb', 'Anti-climb', kind: FieldKind.yesNo),
  FieldDef('fallArrestType', 'Fall arrest type',
      kind: FieldKind.choice, choices: ['Cougar rail', '3/8"Ø cable', 'Trylon rail', 'RAM', 'None']),
  FieldDef('compoundFence', 'Compound fence', kind: FieldKind.yesNo),
], only: _towers);

const orientationGroup = FieldGroup('Tower orientation', [
  FieldDef('leg1', 'Leg 1 / Azimuth 1', kind: FieldKind.number, suffix: '°'),
  FieldDef('leg2', 'Leg 2 / Azimuth 2', kind: FieldKind.number, suffix: '°'),
  FieldDef('leg3', 'Leg 3 / Azimuth 3', kind: FieldKind.number, suffix: '°'),
], only: _towers);

const shelterGroup = FieldGroup('Shelter', [
  FieldDef('shelterType', 'Shelter type', kind: FieldKind.choice, choices: ['Portable / Modular', 'Cabinet', 'Room in building', '-']),
  FieldDef('shelterManufacturer', 'Manufacturer'),
  FieldDef('shelterSize', 'Shelter size', hint: '4064 x 8026mm'),
  FieldDef('generator', 'Generator'),
  FieldDef('acManufacturer', 'AC manufacturer'),
]);

const infoGroups = [projectGroup, inspectionGroup, siteGroup, structureGroup, orientationGroup, shelterGroup];

/// Columns of the small repeating tables.
const referenceCols = [('document', 'Document'), ('by', 'By'), ('dated', 'Dated')];
const powerPlantCols = [
  ('model', 'Power plant model'),
  ('load', 'Current load'),
  ('battery', 'Battery type'),
  ('count', '# of batteries'),
  ('year', 'Year'),
];
const lightCols = [('elevation', 'Elevation'), ('type', 'Light type'), ('vendor', 'Vendor'), ('model', 'Model')];
