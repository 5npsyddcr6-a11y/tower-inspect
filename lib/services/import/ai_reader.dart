import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../data/checklist.dart';
import '../../data/fields.dart';
import '../../models/report.dart';
import '../../models/tower_type.dart';
import 'import_result.dart';

class AiReadError implements Exception {
  final String message;
  AiReadError(this.message);
  @override
  String toString() => message;
}

/// Sends a PDF or photo to Claude and gets back the report fields it finds.
/// Uses the Claude API directly over HTTPS (there is no official Dart SDK).
class AiReader {
  AiReader(this.apiKey);
  final String apiKey;

  static const model = 'claude-opus-5-5';
  static final _infoKeys = [
    for (final g in infoGroups)
      for (final f in g.fields)
        if (!const {'reportDate', 'preparedBy', 'approvedBy', 'approvedByLicence', 'inspectionDate', 'inspectors',
            'temperature', 'windSpeed', 'windDirection', 'weather', 'reportYear'}.contains(f.key))
          f
  ];

  static Map<String, dynamic> _obj(Map<String, dynamic> props) => {
        'type': 'object',
        'properties': props,
        'required': props.keys.toList(),
        'additionalProperties': false,
      };
  static const _s = {'type': 'string'};

  static Map<String, dynamic> get schema => _obj({
        'towerType': {
          'type': 'string',
          'enum': ['guyed', 'selfSupport', 'monopole', 'rooftop', 'unknown'],
        },
        'fields': _obj({for (final f in _infoKeys) f.key: _s}),
        'references': {
          'type': 'array',
          'items': _obj({'document': _s, 'by': _s, 'dated': _s}),
        },
        'powerPlants': {
          'type': 'array',
          'items': _obj({'model': _s, 'load': _s, 'battery': _s, 'count': _s, 'year': _s}),
        },
        'lights': {
          'type': 'array',
          'items': _obj({'elevation': _s, 'type': _s, 'vendor': _s, 'model': _s}),
        },
        'guys': {
          'type': 'array',
          'items': _obj({'level': _s, 'elevation': _s, 'diameter': _s, 'composition': _s, 'initialTension': _s}),
        },
        'deficiencies': {
          'type': 'array',
          'items': _obj({
            'itemId': _s,
            'priority': {
              'type': 'string',
              'enum': ['S', 'R', 'A', 'B', 'C', 'D'],
            },
            'description': _s,
            'recommendation': _s,
          }),
        },
        'notes': {'type': 'array', 'items': _s},
      });

  static String get prompt {
    final fieldList = [
      for (final f in _infoKeys) '- ${f.key}: ${f.label}${f.suffix.isEmpty ? '' : ' (in ${f.suffix}, number only)'}'
    ].join('\n');
    final items = [for (final c in checklistCategories.entries) '${c.key}. ${c.value}'].join('; ');
    return '''
You are helping a telecom tower inspector at Medesa prepare a CAN/CSA S37-24 maintenance inspection report.
The attached document may be a previous inspection report, a tower profile or drawing, a structural analysis,
a site sheet or a photo of an ID tag. Read it and return the information it contains for the new report.

Rules:
- Only report what the document actually shows. Leave a field as an empty string when it is not in the document. Never guess.
- Numbers: give the number only, in the unit asked (metres or millimetres), with a dot for decimals.
- towerType: guyed, selfSupport (self-supporting lattice tower), monopole or rooftop; "unknown" if the document does not say.
- references: drawings or documents the inspector should list as references (title, author or company, date).
- guys: one entry per guy level from a guyed tower profile: level name (e.g. H-1, S-4), attachment elevation in m,
  diameter and grade (e.g. 5/8 B.S., 1/2 EHS), strand composition (e.g. 1x19) and initial tension at 10 °C in kN.
- deficiencies: only when the document is an earlier inspection report. itemId is the checklist item number
  (two parts, e.g. 4.2) from these 14 categories: $items.
- notes: short remarks the inspector should know (e.g. "Structural analysis dated 2019 shows 98% capacity").

Fields:
$fieldList
''';
  }

  Future<ImportResult> read(Uint8List bytes, String mediaType) async {
    if (apiKey.trim().isEmpty) throw AiReadError('Add your Claude API key in Settings first.');
    if (bytes.length > 30 * 1024 * 1024) throw AiReadError('The file is too large (30 MB maximum).');

    final source = {'type': 'base64', 'media_type': mediaType, 'data': base64Encode(bytes)};
    final body = {
      'model': model,
      'max_tokens': 16000,
      'fallbacks': 'default',
      'output_config': {
        'effort': 'medium',
        'format': {'type': 'json_schema', 'schema': schema},
      },
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': mediaType == 'application/pdf' ? 'document' : 'image', 'source': source},
            {'type': 'text', 'text': prompt},
          ],
        },
      ],
    };

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final req = await client.postUrl(Uri.parse('https://api.anthropic.com/v1/messages'));
      req.headers
        ..set('content-type', 'application/json')
        ..set('x-api-key', apiKey.trim())
        ..set('anthropic-version', '2026-10-21')
        ..set('anthropic-beta', 'server-side-fallback-2026-07-01');
      req.add(utf8.encode(jsonEncode(body)));
      final resp = await req.close().timeout(const Duration(minutes: 10));
      final text = await resp.transform(utf8.decoder).join();
      if (resp.statusCode != 200) {
        String msg = text;
        try {
          msg = (jsonDecode(text)['error']?['message'] as String?) ?? text;
        } catch (_) {}
        throw AiReadError(switch (resp.statusCode) {
          401 => 'The Claude API key was refused. Check it in Settings.',
          429 => 'Claude is busy (rate limit). Try again in a minute.',
          413 => 'The file is too large for Claude.',
          _ => 'Claude API error ${resp.statusCode}: $msg',
        });
      }
      final json = jsonDecode(text) as Map<String, dynamic>;
      final stop = json['stop_reason'];
      if (stop == 'refusal') throw AiReadError('Claude declined to read this document.');
      if (stop == 'max_tokens') throw AiReadError('The document has too much content to read in one go.');
      final out = (json['content'] as List).where((b) => b['type'] == 'text').map((b) => b['text'] as String).join();
      return toResult(jsonDecode(out) as Map<String, dynamic>);
    } on SocketException {
      throw AiReadError('No internet connection. Claude AI needs internet; try again at the office.');
    } finally {
      client.close();
    }
  }

  /// Converts Claude's JSON answer into an [ImportResult]. Public for tests.
  static ImportResult toResult(Map<String, dynamic> j) {
    final r = ImportResult('Claude AI');
    final t = j['towerType'] as String?;
    if (t != null && t != 'unknown') r.towerType = TowerType.fromName(t);
    (j['fields'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      final s = (v as String?)?.trim() ?? '';
      if (s.isNotEmpty) r.info[k] = s;
    });
    List<Map<String, String>> rows(String k) => [
          for (final e in (j[k] as List? ?? []))
            {for (final x in (e as Map<String, dynamic>).entries) x.key: '${x.value}'.trim()}
        ];
    r.references.addAll(rows('references'));
    r.powerPlants.addAll(rows('powerPlants'));
    r.lights.addAll(rows('lights'));
    for (final g in rows('guys')) {
      double? n(String? s) => double.tryParse((s ?? '').replaceAll(',', '.'));
      r.guys.add(GuyRow(
        level: g['level'] ?? '',
        elevation: n(g['elevation']),
        diameter: g['diameter'] ?? '',
        composition: g['composition'] ?? '',
        initialTension: n(g['initialTension']),
      ));
    }
    for (final d in rows('deficiencies')) {
      final id = d['itemId'] ?? '';
      if (!RegExp(r'^\d{1,2}\.\d{1,2}$').hasMatch(id)) continue;
      r.deficiencies.add(ImportedDeficiency(id, d['priority'] ?? 'C', d['description'] ?? '', d['recommendation'] ?? ''));
    }
    r.notes.addAll([for (final n in (j['notes'] as List? ?? [])) '$n']);
    return r;
  }
}
