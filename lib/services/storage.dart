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

bool get isMobilePlatform => Platform.isAndroid || Platform.isIOS;

/// Each report lives in its own folder: report.json + photos/.
/// To move a report between the tablet and the PC it is packed into one
/// ".tower" file (a zip) that is shared to OneDrive.
class Storage {
  Storage._(this.root);
  final Directory root;

  static Storage? _instance;
  static Future<Storage> instance() async {
    if (_instance != null) return _instance!;
    // App support folder (AppData on Windows), not Documents, which is often
    // synced by OneDrive and can lock files.
    final docs = isMobilePlatform ? await getApplicationDocumentsDirectory() : await getApplicationSupportDirectory();
    final root = Directory('${docs.path}${Platform.pathSeparator}TowerInspect${Platform.pathSeparator}reports');
    await root.create(recursive: true);
    final st = _instance = Storage._(root);
    await st._migrateFromDocuments(docs);
    st.cleanUp();
    return st;
  }

  /// The first Windows build kept reports in Documents. Move them once.
  Future<void> _migrateFromDocuments(Directory current) async {
    if (isMobilePlatform) return;
    final docs = await getApplicationDocumentsDirectory();
    final old = Directory('${docs.path}${Platform.pathSeparator}TowerInspect${Platform.pathSeparator}reports');
    if (old.path == root.path || !await old.exists()) return;
    await for (final e in old.list()) {
      if (e is! Directory) continue;
      final name = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
      final target = Directory('${root.path}${Platform.pathSeparator}$name');
      if (await target.exists()) continue;
      try {
        await e.rename(target.path);
      } catch (_) {
        await _copyDir(e, target);
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  static Future<void> _copyDir(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final f in from.list(recursive: true)) {
      final rel = f.path.substring(from.path.length + 1);
      if (f is Directory) {
        await Directory('${to.path}${Platform.pathSeparator}$rel').create(recursive: true);
      } else if (f is File) {
        final t = File('${to.path}${Platform.pathSeparator}$rel');
        await t.parent.create(recursive: true);
        await f.copy(t.path);
      }
    }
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

  Future<void> _pending = Future.value();

  /// Saves run one after the other, and delete waits for them, so a save that
  /// finishes late can never bring a deleted report back.
  Future<void> save(Report r) => _pending = _pending.then((_) => _save(r), onError: (_) => _save(r));

  Future<void> _save(Report r) async {
    if (_deleted.contains(r.id)) return;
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

  /// Deletes a report. report.json goes first, so the report leaves the list
  /// even if Windows or a sync tool holds one of its photos open for a moment.
  final _deleted = <String>{};

  Future<void> delete(Report r) async {
    _deleted.add(r.id);
    try {
      await _pending;
    } catch (_) {}
    final d = dirOf(r.id);
    if (!await d.exists()) return;
    final json = File('${d.path}/report.json');
    Object? last;
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (await json.exists()) await json.delete();
        await d.delete(recursive: true);
        return;
      } catch (e) {
        last = e;
        await Future.delayed(Duration(milliseconds: 300 * (attempt + 1)));
      }
    }
    // The report is already gone from the list; leftover photos are cleaned next start.
    if (await json.exists()) throw last ?? Exception('Could not delete the report');
  }

  /// Removes folders of deleted reports whose photos could not be removed at the time.
  Future<void> cleanUp() async {
    await for (final e in root.list()) {
      if (e is Directory && !await File('${e.path}/report.json').exists()) {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// Copies a photo into the report, fixing rotation and limiting its size,
  /// so every photo has the same quality in the PDF. Returns the relative path.
  Future<String> addPhoto(Report r, Uint8List bytes) async {
    final name = 'photos/${uuid.v4()}.jpg';
    final f = fileOf(r, name);
    await f.parent.create(recursive: true);
    final out = await normalisePhoto(bytes);
    await f.writeAsBytes(out);
    return name;
  }

  static Future<Uint8List> normalisePhoto(Uint8List bytes) async {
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
    _deleted.remove(r.id);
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
