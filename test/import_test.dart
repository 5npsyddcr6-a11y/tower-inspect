import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tower_inspect/models/tower_type.dart';
import 'package:tower_inspect/services/import/report_parser.dart';
import 'package:tower_inspect/services/import/ai_reader.dart';

String fx(String n) => File('test/fixtures/$n.txt').readAsStringSync();

void main() {
  test('guyed report', () {
    final r = MedesaReportParser.parse(fx('AB001028'));
    expect(r.towerType, TowerType.guyed);
    expect(r.info['siteCode'], 'AB001028');
    expect(r.info['siteName'], 'Ralston');
    expect(r.info['address'], '99999, SE 4 1 79 W4,\nCypress County, AB.');
    expect(r.info['structureHeight'], '90');
    expect(r.info['topWidth'], '900');
    expect(r.info['fallArrestType'], '3/8"Ø cable');
    expect(r.info['shelterManufacturer'], 'Westower');
    expect(r.info['shelterType'], 'Portable / Modular');
    expect(r.info['elevationMsl'], '776');
    expect(r.references.single['document'], 'AB1028 Ralston tower profile As Built.pdf');
    expect(r.references.single['by'], 'WesTower Communications');
    expect(r.powerPlants.single, {'model': 'Lorain', 'load': '38 A', 'battery': 'NSB170HT', 'count': '4', 'year': '2024'});
    expect(r.lights.length, 2);
    expect(r.lights[1]['type'], 'Beacon Light');
    expect(r.lights[1]['vendor'], 'Dialight');
    expect(r.deficiencies.length, 13);
    expect(r.deficiencies.first.itemId, '2.2');
    expect(r.deficiencies.first.priority, 'R');
  });

  test('monopole, self-support and rooftop reports', () {
    final m = MedesaReportParser.parse(fx('PQ000030'));
    expect(m.towerType, TowerType.monopole);
    expect(m.info['topDiameter'], '914');
    expect(m.info['generator'], 'Cummins');
    expect(m.lights, isEmpty);
    final d = m.deficiencies.firstWhere((x) => x.itemId == '4.1');
    expect(d.description, 'Unused / cut transmission lines still in place in the shelter.');
    expect(d.recommendation, 'Remove all unused or cut transmission lines if no future use is planned.');

    final s = MedesaReportParser.parse(fx('PQ002596'));
    expect(s.towerType, TowerType.selfSupport);
    expect(s.info['bottomWidth'], '8670');
    expect(s.lights[1]['vendor'], 'Dialight - RVA');

    final r = MedesaReportParser.parse(fx('PQ002862'));
    expect(r.towerType, isNull); // rooftop reports have no structure table
    expect(r.info['siteName'], "Montreal - Galerie D'Anjou / Bombardier");
    expect(r.info['shelterType'], 'Portable / Modular');
    expect(r.powerPlants.single['count'], '16');
  });

  test('Claude answer is converted, schema is strict', () {
    void strict(Map<String, dynamic> s) {
      if (s['type'] == 'object') {
        expect(s['additionalProperties'], false);
        expect((s['required'] as List).toSet(), (s['properties'] as Map).keys.toSet());
        (s['properties'] as Map).values.forEach((v) => strict(v as Map<String, dynamic>));
      } else if (s['type'] == 'array') {
        strict(s['items'] as Map<String, dynamic>);
      }
    }
    strict(AiReader.schema);
    final r = AiReader.toResult({
      'towerType': 'guyed',
      'fields': {'siteCode': 'AB001028', 'structureHeight': '90', 'manufacturer': ''},
      'references': [{'document': 'Profile', 'by': 'WesTower', 'dated': '2006'}],
      'powerPlants': [],
      'lights': [],
      'guys': [{'level': 'H-1', 'elevation': '18,7', 'diameter': '7/16 G.S.', 'composition': '1x7', 'initialTension': '8.67'}],
      'deficiencies': [{'itemId': '4.2', 'priority': 'C', 'description': 'x', 'recommendation': 'y'}, {'itemId': 'bad', 'priority': 'C', 'description': '', 'recommendation': ''}],
      'notes': ['n'],
    });
    expect(r.towerType, TowerType.guyed);
    expect(r.info, {'siteCode': 'AB001028', 'structureHeight': '90'});
    expect(r.guys.single.elevation, 18.7);
    expect(r.deficiencies.length, 1);
  });
}
