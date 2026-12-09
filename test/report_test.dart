import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:tower_inspect/models/report.dart';
import 'package:tower_inspect/models/tower_type.dart';
import 'package:tower_inspect/services/calc.dart';
import 'package:tower_inspect/services/numbering.dart';
import 'package:tower_inspect/services/pdf_report.dart';
import 'package:tower_inspect/services/storage.dart';
import 'ralston_sample.dart';

PdfAssets loadAssets() {
  Uint8List f(String p) => File(p).readAsBytesSync();
  return PdfAssets(
    regular: f('assets/fonts/Carlito-Regular.ttf'),
    bold: f('assets/fonts/Carlito-Bold.ttf'),
    italic: f('assets/fonts/Carlito-Italic.ttf'),
    clientLogo: f('assets/logos/terrion.jpg'),
    medesaLogo: f('assets/logos/medesa.jpg'),
    groupLogo: f('assets/logos/madysta.jpg'),
  );
}

void main() {
  test('verticality and twist match the Ralston report', () {
    final res = computeVerticality(ralston().verticality);
    // Allowed values printed in the 2026 report.
    expect(res.map((r) => r.allowedTotal).toList(), [180, 174, 132, 84, 37]);
    expect(res.map((r) => r.allowedRelative).toList(), [6, 42, 48, 47, 37]);
    expect(res.map((r) => r.twistAllowedTotal).toList(), [5.0, 5.0, 5.0, 5.0, 3.1]);
    expect(res.map((r) => r.twistAllowedRelative).toList(), [0.5, 3.5, 4.0, 3.9, 3.1]);
    expect(res.map((r) => r.twistRelative).toList(), [-0.2, -0.4, -0.5, -1.1, -0.4]);
    expect(res.first.relativeFails, isTrue); // 13-14 mm > 6 mm, red in the report
    expect(res.any((r) => r.twistFails), isFalse); // twist complies
  });

  test('guy tension difference and tolerance', () {
    final g = ralston().guys.first;
    final c = computeGuyRow(g).first;
    expect(c.diffPct!.toStringAsFixed(2), '-12.47'); // report shows -12.44% from unrounded inputs
    expect(c.fails, isTrue);
  });

  test('deficiency numbering follows the report', () {
    final n = numberDeficiencies(ralston(photos: ['a']));
    expect(n.map((x) => x.number).take(5).toList(), ['2.2.1', '2.2.2', '4.1', '4.2.1', '4.2.2']);
    expect(n[1].photoRange, '2-4');
  });

  test('report survives a save / load round trip', () {
    final r = ralston(photos: ['photos/a.jpg']);
    final back = Report.fromJson(jsonDecode(jsonEncode(r.toJson())));
    expect(back.toJson(), r.toJson());
  });

  test('delete removes a report even with a save still running', () async {
    final st = Storage.at('${Directory.systemTemp.path}/tower-del-${DateTime.now().microsecondsSinceEpoch}');
    final r = st.create(TowerType.guyed);
    await st.save(r);
    st.save(r); // not awaited, as when the editor closes
    await st.delete(r);
    await Future.delayed(const Duration(milliseconds: 200));
    expect(await st.list(), isEmpty);
    expect(st.dirOf(r.id).existsSync(), isFalse);
  });

  test('builds the PDF for every tower type', () async {
    final dir = Directory('/tmp/pdfs/photos');
    final photos = dir.existsSync()
        ? (dir.listSync().whereType<File>().where((f) => f.lengthSync() > 30000).map((f) => f.path).toList()..sort())
        : <String>[];
    Future<Uint8List?> load(String p) async => File(p).existsSync() ? File(p).readAsBytesSync() : null;
    for (final t in TowerType.values) {
      final r = ralston(photos: photos)..type = t;
      final bytes = await ReportPdf(r, loadAssets(), load).build();
      expect(bytes.length, greaterThan(10000));
      File('${Directory.systemTemp.path}/tower-out-${t.name}.pdf').writeAsBytesSync(bytes);
    }
  });
}
