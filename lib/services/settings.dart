import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Small settings file kept next to the reports, on this device only.
class AppSettings {
  AppSettings._(this._file, this._data);
  final File _file;
  final Map<String, dynamic> _data;

  static AppSettings? _instance;
  static Future<AppSettings> instance() async {
    if (_instance != null) return _instance!;
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}${Platform.pathSeparator}settings.json');
    Map<String, dynamic> data = {};
    if (await f.exists()) {
      try {
        data = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    return _instance = AppSettings._(f, data);
  }

  String get claudeApiKey => (_data['claudeApiKey'] as String?) ?? '';
  set claudeApiKey(String v) => _data['claudeApiKey'] = v.trim();

  String? get towerSheetPath => _data['towerSheetPath'] as String?;
  set towerSheetPath(String? v) => _data['towerSheetPath'] = v;

  Future<void> save() async {
    await _file.parent.create(recursive: true);
    await _file.writeAsString(jsonEncode(_data));
  }
}
