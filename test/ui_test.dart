import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tower_inspect/models/tower_type.dart';
import 'package:tower_inspect/services/storage.dart';
import 'package:tower_inspect/ui/editor_screen.dart';
import 'ralston_sample.dart';

Future<void> loadFonts() async {
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Carlito-Regular.ttf').readAsBytesSync())))
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Carlito-Bold.ttf').readAsBytesSync())));
  await loader.load();
  final icons = File('/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

void main() {
  final shots = Platform.environment['SHOTS'] == '1';
  setUpAll(loadFonts);

  for (final type in TowerType.values) {
    testWidgets('every section renders for ${type.label}', (t) async {
      t.view.physicalSize = const Size(1600, 1000);
      t.view.devicePixelRatio = 1;
      final storage = Storage.at('/tmp/towertest/${type.name}');
      final r = ralston()..type = type;
      await t.pumpWidget(MaterialApp(
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B2A6B)), fontFamily: 'Roboto'),
        home: EditorScreen(storage: storage, report: r),
      ));
      await t.pumpAndSettle();
      final labels = ['Site & inspection', 'Checklist', 'Deficiencies', 'Site photos', if (type.hasMeasurements) 'Measurements', 'Review & PDF'];
      for (final l in labels) {
        await t.tap(find.text(l).first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (shots && type == TowerType.guyed) {
          await expectLater(find.byType(EditorScreen), matchesGoldenFile('shots/${l.replaceAll(RegExp(r'[^a-zA-Z]'), '_')}.png'));
        }
      }
      // Leave the screen so the controller saves and its timer stops.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
