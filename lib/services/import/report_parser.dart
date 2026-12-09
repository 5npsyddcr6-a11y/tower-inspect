import '../../models/tower_type.dart';
import 'import_result.dart';

/// Reads the text of a previous Medesa CSA inspection report (the format of
/// the 2026 reports) and pulls out the values that stay the same from one
/// year to the next. Works offline, on the PDF's text only.
class MedesaReportParser {
  /// Label in the report -> field key in the app.
  static const _labels = <String, String>{
    'Site code:': 'siteCode',
    'Site name:': 'siteName',
    'Site address:': 'address',
    'Latitude:': 'latitude',
    'Longitude:': 'longitude',
    'Elevation (MSL):': 'elevationMsl',
    'Manufacturer:': 'manufacturer',
    'Construction Year:': 'constructionYear',
    'Structure type:': 'structureType',
    'Structure height:': 'structureHeight',
    'Cross section:': 'crossSection',
    'Top width (g/g):': 'topWidth',
    'Bottom width (g/g):': 'bottomWidth',
    'Top diameter:': 'topDiameter',
    'Bottom diameter:': 'bottomDiameter',
    'Construction type:': 'constructionType',
    'Anti-climb:': 'antiClimb',
    'Fall arrest Type:': 'fallArrestType',
    'Compound fence:': 'compoundFence',
    'Shelter type :': 'shelterType',
    'Shelter type:': 'shelterType',
    'Type :': 'shelterType',
    'Generator:': 'generator',
    'Shelter size:': 'shelterSize',
    'AC manufacturer:': 'acManufacturer',
  };

  static bool looksLikeMedesaReport(String text) =>
      text.contains('SITE COORDINATES') && text.contains('DEFICIENCY LIST');

  static ImportResult parse(String text) {
    final res = ImportResult('Previous inspection report');
    final lines = text
        .replaceAll('\r', '')
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();

    _siteInfo(lines, res);
    _references(lines, res);
    _powerPlant(lines, res);
    _lights(lines, res);
    _deficiencies(lines, res);

    final pm = RegExp(r'Project N\s?o\s?:\s*(\d+)', caseSensitive: false).firstMatch(text);
    if (pm != null) res.notes.add('Last report was project no. ${pm.group(1)}.');
    return res;
  }

  static int _index(List<String> lines, bool Function(String) test, [int from = 0]) {
    for (var i = from; i < lines.length; i++) {
      if (test(lines[i])) return i;
    }
    return -1;
  }

  static bool _isFooter(String l) =>
      l.startsWith('Project N') || l.startsWith('Document:') || RegExp(r'Page \|').hasMatch(l);

  /// The site code + name repeated at the top of every page.
  static bool _isPageHeader(String l) => RegExp(r'^[A-Z]{2}\d{6}\s').hasMatch(l);

  static bool _isHeading(String l) =>
      l.length > 3 && l == l.toUpperCase() && RegExp(r'[A-Z]{3}').hasMatch(l) && !l.contains(':');

  static void _siteInfo(List<String> lines, ImportResult res) {
    final start = _index(lines, (l) => l == 'SITE COORDINATES');
    if (start < 0) return;
    var section = 'site';
    String? lastLeft;
    for (var i = start + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l.startsWith('Power plant model') || l.contains('LOADING') || l == 'TOWER LIGHTING SYSTEM') break;
      if (_isFooter(l)) continue;
      if (l == 'STRUCTURE INFORMATION') {
        section = 'structure';
        lastLeft = null;
        continue;
      }
      if (l == 'SHELTER INFORMATION') {
        section = 'shelter';
        lastLeft = null;
        continue;
      }
      // Find every known label on the line, keeping the longest at a given spot.
      final hits = <(int, String)>[];
      for (final label in _labels.keys) {
        var at = l.indexOf(label);
        while (at >= 0) {
          final overlaps = hits.any((h) => at >= h.$1 && at < h.$1 + h.$2.length);
          if (!overlaps) hits.add((at, label));
          at = l.indexOf(label, at + 1);
        }
      }
      hits.sort((a, b) => a.$1.compareTo(b.$1));
      // "Shelter type :" also contains "Type :" - drop labels inside another.
      hits.removeWhere((h) => hits.any((o) => o != h && h.$1 > o.$1 && h.$1 < o.$1 + o.$2.length));
      if (hits.isEmpty) {
        // Continuation of the left-hand value of the previous line (wrapped address or name).
        if (lastLeft != null && !_isHeading(l)) {
          final sep = lastLeft == 'address' ? '\n' : ' ';
          res.info[lastLeft] = '${res.info[lastLeft] ?? ''}$sep$l'.trim();
        }
        continue;
      }
      for (var k = 0; k < hits.length; k++) {
        final (at, label) = hits[k];
        final end = k + 1 < hits.length ? hits[k + 1].$1 : l.length;
        var value = l.substring(at + label.length, end).trim();
        var key = _labels[label]!;
        if (key == 'manufacturer' && section == 'shelter') key = 'shelterManufacturer';
        if (key == 'structureType') {
          res.towerType = _towerType(value);
          continue;
        }
        value = _clean(key, value);
        if (value.isNotEmpty && value != '-') res.info[key] = value;
        if (k == 0) lastLeft = key;
      }
    }
  }

  static TowerType? _towerType(String v) {
    final s = v.toLowerCase();
    if (s.contains('guy')) return TowerType.guyed;
    if (s.contains('self')) return TowerType.selfSupport;
    if (s.contains('mono')) return TowerType.monopole;
    if (s.contains('roof')) return TowerType.rooftop;
    return null;
  }

  static String _clean(String key, String v) {
    String num(String s) {
      final m = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(s);
      return m == null ? s : m.group(0)!.replaceAll(',', '.');
    }

    switch (key) {
      case 'structureHeight':
      case 'elevationMsl':
        return _trimZeros(num(v));
      case 'topWidth':
      case 'bottomWidth':
      case 'topDiameter':
      case 'bottomDiameter':
        return num(v);
      default:
        return v;
    }
  }

  static String _trimZeros(String s) {
    final d = double.tryParse(s);
    if (d == null) return s;
    return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
  }

  static void _references(List<String> lines, ImportResult res) {
    final start = _index(lines, (l) => l.startsWith('REFERENCE DOCUMENTS'));
    if (start < 0) return;
    Map<String, String>? cur;
    for (var i = start + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l.startsWith('INSPECTION DATA')) break;
      final doc = RegExp(r'^-?\s*Document\s*:\s*(.*)$').firstMatch(l);
      final by = RegExp(r'^By\s*:\s*(.*)$').firstMatch(l);
      final dated = RegExp(r'^Dated\s*:\s*(.*)$').firstMatch(l);
      if (doc != null && !l.contains('CSA Inspection Report')) {
        cur = {'document': doc.group(1)!.replaceAll(RegExp('[«»]'), '').trim()};
        res.references.add(cur);
      } else if (by != null && cur != null) {
        cur['by'] = by.group(1)!.trim();
      } else if (dated != null && cur != null) {
        cur['dated'] = dated.group(1)!.trim();
      }
    }
  }

  static void _powerPlant(List<String> lines, ImportResult res) {
    final start = _index(lines, (l) => l.startsWith('Power plant model'));
    if (start < 0) return;
    for (var i = start + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l == 'Year' || l == '# of' || l == 'batteries') continue;
      if (_isHeading(l) || _isFooter(l) || _isPageHeader(l)) break;
      final t = l.split(' ');
      if (t.length < 3) break;
      final year = t.removeLast();
      final count = t.removeLast();
      final model = t.removeAt(0);
      // Load is a number with an optional unit ("38 A", "1200 max", "180.33").
      var load = t.isNotEmpty ? t.removeAt(0) : '';
      if (t.isNotEmpty && RegExp(r'^(A|amps?|max|kW)$', caseSensitive: false).hasMatch(t.first)) {
        load = '$load ${t.removeAt(0)}';
      }
      res.powerPlants.add({
        'model': model,
        'load': load,
        'battery': t.join(' '),
        'count': count,
        'year': year == '-' ? '' : year,
      });
    }
  }

  static void _lights(List<String> lines, ImportResult res) {
    final start = _index(lines, (l) => l == 'TOWER LIGHTING SYSTEM');
    if (start < 0) return;
    final typeRe = RegExp(r'^(.*\b(?:light|beacon|strobe|marker))\s+(.*)$', caseSensitive: false);
    for (var i = start + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l.startsWith('Elevation')) continue;
      if (_isHeading(l) || _isFooter(l) || _isPageHeader(l) || l.contains('LOADING')) break;
      if (RegExp(r'^[-\s]+$').hasMatch(l)) continue;
      final sp = l.indexOf(' ');
      if (sp < 0) break;
      final elev = l.substring(0, sp);
      if (!RegExp(r'^\d').hasMatch(elev)) break;
      final rest = l.substring(sp + 1);
      final m = typeRe.firstMatch(rest);
      var type = rest, vendor = '', model = '';
      if (m != null) {
        type = m.group(1)!;
        final after = m.group(2)!;
        // Vendor is the next word, with an optional "- XXX" suffix ("Dialight - RVA").
        final vm = RegExp(r'^(\S+(?:\s-\s\S+)?)\s*(.*)$').firstMatch(after);
        vendor = vm?.group(1) ?? after;
        model = vm?.group(2) ?? '';
      }
      res.lights.add({'elevation': elev.replaceAll(RegExp(r'm$'), ''), 'type': type, 'vendor': vendor, 'model': model});
    }
  }

  static void _deficiencies(List<String> lines, ImportResult res) {
    final start = _index(lines, (l) => l == 'DEFICIENCY LIST');
    if (start < 0) return;
    final rowStart = RegExp(r'^(\d{1,2}\.\d{1,2}(?:\.\d+)?)\s+([SRABCD])\b\s*(.*)$');
    final catRow = RegExp(r'^\d{1,2}\.0\s');
    String? id, pr;
    final body = <String>[];

    void flush() {
      if (id == null) return;
      final text = body.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      // Drop photo numbers ("1 2", "18- 20", "-") left at the end of the row.
      final cleaned = text.replaceAll(RegExp(r'(\s+(\d+-?|-))+$'), '').trim();
      final (d, r) = _splitSentence(cleaned);
      final parts = id!.split('.');
      final itemId = parts.length > 2 ? '${parts[0]}.${parts[1]}' : id!;
      res.deficiencies.add(ImportedDeficiency(itemId, pr!, d, r));
      id = null;
      body.clear();
    }

    for (var i = start + 1; i < lines.length; i++) {
      final l = lines[i];
      if (l.startsWith('DEFICIENCY PHOTOS') || l.startsWith('Legend')) break;
      if (_isFooter(l) || l.startsWith('No deficiency')) continue;
      final m = rowStart.firstMatch(l);
      if (m != null) {
        flush();
        id = m.group(1);
        pr = m.group(2);
        if (m.group(3)!.isNotEmpty) body.add(m.group(3)!);
        continue;
      }
      if (catRow.hasMatch(l)) {
        flush();
        continue;
      }
      if (id != null && !RegExp(r'^(N°|Priority|Critical|Repaired|Major|Minor|Description|#|Photos)').hasMatch(l)) {
        // Skip the repeated page header (site code + name).
        if (RegExp(r'^[A-Z]{2}\d{6}\s').hasMatch(l)) continue;
        body.add(l);
      }
    }
    flush();
  }

  static const _verbs =
      'Reinstall|Install|Remove|Repair|Replace|Tighten|Re-tape|Attach|Add|Secure|Seal|Clean|Adjust|Inspect|Monitor|Verify|Reconnect|Paint|Apply';

  /// The description is the first sentence, the recommendation the rest.
  /// Without a full stop, the recommendation starts at the first action verb.
  static (String, String) _splitSentence(String s) {
    String cap(String x) => x.isEmpty ? x : x[0].toUpperCase() + x.substring(1);
    var m = RegExp(r'^(.+?[.!?])\s+(\S.*)$').firstMatch(s);
    m ??= RegExp('^(.+?)\\s+((?:$_verbs)\\b.*)\$', caseSensitive: false).firstMatch(s);
    if (m == null) return (s, '');
    var d = m.group(1)!.trim();
    if (!RegExp(r'[.!?]$').hasMatch(d)) d = '$d.';
    return (d, cap(m.group(2)!.trim()));
  }
}
