import 'package:tower_inspect/models/report.dart';
import 'package:tower_inspect/models/tower_type.dart';
import 'package:tower_inspect/data/photo_slots.dart';

/// The AB001028 Ralston guyed report (2026), re-entered as test data.
Report ralston({List<String> photos = const []}) {
  var pi = 0;
  List<String> take(int n) {
    final out = <String>[];
    for (var i = 0; i < n && photos.isNotEmpty; i++) {
      out.add(photos[pi++ % photos.length]);
    }
    return out;
  }

  final r = Report(id: 'ralston-test', type: TowerType.guyed);
  r.info.addAll({
    'projectNo': '8268003',
    'client': 'Terrion / TELUS',
    'reportYear': '2026',
    'reportDate': '2026-06-22',
    'preparedBy': 'Stéphane Bourassa, tech.',
    'approvedBy': 'Johanne Dessureault, P. Eng.',
    'approvedByLicence': 'n° APEGA 255279',
    'inspectionDate': '2026-05-07',
    'inspectors': 'Harold Mark Collins\nWargir Kadir',
    'temperature': '22',
    'windSpeed': '25',
    'windDirection': 'North-West',
    'weather': 'Mixed sky',
    'siteCode': 'AB001028',
    'siteName': 'Ralston',
    'address': '99999, SE 4 1 79 W4,\nCypress County, AB.',
    'latitude': '50° 23\' 42,0"',
    'longitude': '111° 10\' 30,0" (-111.174919°)',
    'elevationMsl': '776.0',
    'manufacturer': 'Westower',
    'constructionYear': '2006',
    'structureHeight': '90.00',
    'crossSection': 'Triangular',
    'constructionType': 'Bolted',
    'topWidth': '900',
    'bottomWidth': '900',
    'antiClimb': 'Yes',
    'fallArrestType': '3/8"Ø cable',
    'compoundFence': 'Yes',
    'leg1': '80',
    'leg2': '200',
    'leg3': '320',
    'shelterType': 'Portable / Modular',
    'shelterManufacturer': 'Westower',
    'shelterSize': '4064 x 8026mm',
    'generator': '-',
    'acManufacturer': 'Bard',
  });
  r.references.add({'document': 'AB1028 Ralston tower profile As Built.pdf', 'by': 'WesTower Communications', 'dated': '20 june 2006'});
  r.powerPlants.add({'model': 'Lorain', 'load': '38 A', 'battery': 'NSB170HT', 'count': '4', 'year': '2024'});
  r.lights.addAll([
    {'elevation': '50', 'type': 'Obstruction light', 'vendor': 'Dialight', 'model': 'RTO Series'},
    {'elevation': '90', 'type': 'Beacon Light', 'vendor': 'Dialight', 'model': 'L864 Flashing IR Beacon'},
  ]);
  var n = 0;
  Deficiency d(String item, String p, String desc, String rec, int photosCount) => Deficiency(
      uid: 'd${n++}', itemId: item, priority: Priority.fromCode(p), description: desc, recommendation: rec, photos: take(photosCount));
  r.deficiencies.addAll([
    d('2.2', 'R', 'There are many moths on the floor of the shelter.', 'The floor has been swept.', 1),
    d('2.2', 'R', 'Garbage was left behind.', 'The waste is deposited and a new bag is put in place.', 3),
    d('4.1', 'C', 'Cut transmission lines still in place.', 'Remove cut transmission lines if no future use is planned.', 2),
    d('4.2', 'C', 'The hangers for the DC line are missing.', 'Install supports to secure DC lines.', 2),
    d('4.2', 'C', 'The hangers for the RF and fiber lines at 90m are missing.', 'Install supports to secure RF and fiber lines.', 2),
    d('5.1', 'R', 'Required warning sign at entry fence are missing.', 'Warning sign installed', 2),
    d('5.6', 'R', 'Installed obstructions sign under the boom.', '', 2),
    d('7.3', 'C', 'Anode lead at anchor 3 is not properly connected to anchor shaft.', 'Reconnect anode lead and verify continuity.', 1),
    d('8.8', 'C', 'Emergency lighting is not operational.', 'Replace battery or fixture and test system.', 1),
    d('9.3', 'C', 'Guy tension does not meet CSA S37-24 requirements.', 'Adjust guy tension to meet CSA S37-24.', 0),
    d('10.2', 'C', 'Cut grounding cables at busbar still in place.', 'Remove cut grounding cables.', 1),
    d('13.6', 'B', 'Guy grips show signs of slippage.', 'Reinstall or replace guy grips and verify tension.', 3),
    d('13.11', 'R', 'The cap at the top of fall arrest show deterioration.', 'Replaced', 2),
  ]);
  for (final x in r.deficiencies) {
    r.answer(x.itemId).status = CheckStatus.insat;
  }
  r.sitePhotos = [
    for (final s in defaultPhotoSlots(TowerType.guyed))
      SitePhoto(uid: 's${n++}', title: s.$1, subtitle: s.$2, path: take(1).firstOrNull),
  ];
  r.coverPhoto = photos.isEmpty ? null : photos.first;
  r.verticality = [
    VertRow(level: 'Top', elevation: 90.0, displacement: 74, direction: 345, twist: -2.6),
    VertRow(level: 'S-4', elevation: 87.0, displacement: 67, direction: 355, twist: -2.4),
    VertRow(level: 'H-3', elevation: 66.0, displacement: 49, direction: 0, twist: -2.0),
    VertRow(level: 'H-2', elevation: 42.0, displacement: 45, direction: 5, twist: -1.5),
    VertRow(level: 'H-1', elevation: 18.7, displacement: 9, direction: 331, twist: -0.4),
  ];
  r.verticalityNote = 'The values highlighted in red exceed the tolerance of the specified criteria. However, we consider the verticality of the structure to be acceptable.';
  r.guys = [
    GuyRow(level: 'S-4', elevation: 87, diameter: '5/8 B.S.', composition: '1 x 19', initialTension: 21.35, position: 'Right',
        specified10: [21.87, 21.91, 21.90], measured: [17.90, 16.80, 18.30], required: [20.45, 20.36, 20.36]),
    GuyRow(level: 'S-4', elevation: 87, diameter: '5/8 B.S.', composition: '1 x 19', initialTension: 21.35, position: 'Left',
        specified10: [21.87, 21.91, 21.90], measured: [17.41, 16.61, 18.24], required: [20.45, 20.36, 20.36]),
    GuyRow(level: 'H-3', elevation: 66, diameter: '5/8 B.S.', composition: '1 x 19', initialTension: 21.35,
        specified10: [21.75, 21.78, 21.78], measured: [16.46, 17.10, 17.50], required: [20.06, 20.10, 20.10]),
    GuyRow(level: 'H-2', elevation: 42, diameter: '1/2 G.S.', composition: '1x7', initialTension: 11.34,
        specified10: [11.50, 11.52, 11.52], measured: [7.92, 8.40, 8.80], required: [10.11, 10.12, 10.12]),
    GuyRow(level: 'H-1', elevation: 18.7, diameter: '7/16 G.S.', composition: '1x7', initialTension: 8.67,
        specified10: [8.72, 8.74, 8.74], measured: [4.44, 5.10, 5.40], required: [7.33, 7.35, 7.35]),
  ];
  return r;
}
