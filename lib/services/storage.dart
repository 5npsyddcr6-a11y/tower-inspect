import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/report.dart';
import '../models/tower_type.dart';
import '../data/photo_slots.dart';

const uuid = Uuid();

/// Each report lives in its own folder: report.json + photos/.
/// To move a report between the tablet and the PC it is packed into one
/// ".tower" file (a zip) that is shared to OneDrive.
class Storage {
  Storage._(this.root);
  final Directory root;

  static Storage? _instance;
  static Future<Storage> instance() async {
    if (_instance != null) return _instance!;
    final docs = await getApplicationDocumentsDirectory();
    final root = Directory('${docs.path}${Platform.pathSeparator}TowerInspect${Platform.pathSeparator}reports');
    await root.create(recursive: true);
    return _instance = Storage._(root);
  }

  /// For tests: use a custom folder.
  static Storage at(String path) {
    final d = Directory(path)..createSync(recursive: true);
    return _instance = Storage._(d);
  }

  Directory dirOf(String id) => Directory('${root.path}/$id');
  File fileOf(Report r, String rel) => File('${dirOf(r.id).path}/$rel');

  Report create(TowerType type) {
    final r = Report(id: uuid.v4(), type: type);
    r.info['reportYear'] = '${DateTime.now().year}';
    r.info['client'] = 'Terrion / TELUS';
    r.sitePhotos = defaultPhotoSlots(type)
        .map((s) => SitePhoto(uid: uuid.v4(), title: s.$1, subtitle: s.$2))
        .toList();
    if (type.hasVerticality) {
      r.verticality = [VertRow(level: 'Top')];
    }
    return r;
  }

  Future<void> save(Report r) async {
    r.updatedAt = DateTime.now();
    final d = dirOf(r.id);
    await Directory('${d.path}/photos').create(recursive: true);
    final tmp = File('${d.path}/report.json.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent(' ').convert(r.toJson()));
    await tmp.rename('${d.path}/report.json');
  }

  Future<List<Report>> list() async {
    final out = <Report>[];
    await for (final e in root.list()) {
      if (e is Directory) {
        final f = File('${e.path}/report.json');
        if (await f.exists()) {
          try {
            out.add(Report.fromJson(jsonDecode(await f.readAsString())));
          } catch (_) {}
        }
      }
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<void> delete(Report r) async {
    final d = dirOf(r.id);
    if (await d.exists()) await d.delete(recursive: true);
  }

  /// Copies a photo into the report, fixing rotation and limiting its size,
  /// so every photo has the same quality in the PDF. Returns the relative path.
  Future<String> addPhoto(Report r, Uint8List bytes) async {
    final name = 'photos/${uuid.v4()}.jpg';
    final f = fileOf(r, name);
    await f.parent.create(recursive: true);
    final out = await _normalise(bytes);
    await f.writeAsBytes(out);
    return name;
  }

  static Future<Uint8List> _normalise(Uint8List bytes) async {
    final cmd = img.Command()
      ..decodeImage(bytes)
      ..bakeOrientation()
      ..copyResize(width: 1600, maintainAspect: true)
      ..encodeJpg(quality: 85);
    try {
      final res = await cmd.executeThread();
      final o = res.outputBytes;
      if (o != null) return o;
    } catch (_) {}
    return bytes;
  }

  /// Packs a report into a single .tower file and returns it.
  Future<File> export(Report r) async {
    await save(r);
    final tmp = await getTemporaryDirectory();
    final safe = r.title.isEmpty ? r.id : r.title.replaceAll(RegExp(r'[^\w\- ]'), '_');
    final out = File('${tmp.path}/$safe.tower');
    final enc = ZipFileEncoder();
    enc.create(out.path);
    await enc.addDirectory(dirOf(r.id), includeDirName: false);
    await enc.close();
    return out;
  }

  /// Imports a .tower file. If the report already exists here it is replaced.
  Future<Report> import(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final jsonFile = archive.findFile('report.json');
    if (jsonFile == null) throw const FormatException('Not a report file (report.json missing).');
    final r = Report.fromJson(jsonDecode(utf8.decode(jsonFile.content as List<int>)));
    final d = dirOf(r.id);
    if (await d.exists()) await d.delete(recursive: true);
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final name = f.name.replaceAll('\\', '/');
      if (name.contains('..')) continue;
      final target = File('${d.path}/$name');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(f.content as List<int>);
    }
    return r;
  }
}
