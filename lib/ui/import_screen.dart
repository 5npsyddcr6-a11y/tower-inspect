import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../data/checklist.dart';
import '../data/fields.dart';
import '../models/report.dart';
import '../services/import/ai_reader.dart';
import '../services/import/import_result.dart';
import '../services/import/pdf_text.dart';
import '../services/import/report_parser.dart';
import '../services/settings.dart';
import '../services/storage.dart';
import 'controller.dart';

String _labelOf(String key) {
  for (final g in infoGroups) {
    for (final f in g.fields) {
      if (f.key == key) return f.label;
    }
  }
  return key;
}

/// Lets the inspector pick a PDF or photo, reads it offline or with Claude,
/// then shows what was found so they can choose what goes into the report.
Future<void> importFromFile(BuildContext context, ReportController ctl, {bool forceAi = false}) async {
  final file = await openFile(acceptedTypeGroups: [
    const XTypeGroup(label: 'PDF or photo', extensions: ['pdf', 'jpg', 'jpeg', 'png']),
  ]);
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  final isPdf = file.name.toLowerCase().endsWith('.pdf');
  if (!context.mounted) return;

  final result = await showDialog<ImportResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReadingDialog(bytes: bytes, isPdf: isPdf, name: file.name, forceAi: forceAi),
  );
  if (result == null || !context.mounted) return;
  if (result.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing usable was found in that file.')));
    return;
  }
  await Navigator.push(context, MaterialPageRoute(builder: (_) => ImportReviewScreen(ctl: ctl, result: result)));
}

class _ReadingDialog extends StatefulWidget {
  const _ReadingDialog({required this.bytes, required this.isPdf, required this.name, required this.forceAi});
  final Uint8List bytes;
  final bool isPdf;
  final String name;
  final bool forceAi;
  @override
  State<_ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<_ReadingDialog> {
  String status = 'Reading the file…';
  String? error;
  bool offerAi = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run({bool ai = false}) async {
    setState(() {
      error = null;
      offerAi = false;
    });
    try {
      if (widget.isPdf && !ai && !widget.forceAi) {
        final text = await extractPdfText(widget.bytes);
        if (MedesaReportParser.looksLikeMedesaReport(text)) {
          final r = MedesaReportParser.parse(text);
          if (mounted) Navigator.pop(context, r);
          return;
        }
      }
      final settings = await AppSettings.instance();
      if (settings.claudeApiKey.isEmpty) {
        setState(() => error = 'This is not a previous Medesa report, so it needs Claude AI to read it. '
            'Add your Claude API key in Settings (home screen, gear icon) and try again.');
        return;
      }
      setState(() => status = 'Claude is reading ${widget.name}… this can take up to a minute.');
      final media = widget.isPdf
          ? 'application/pdf'
          : widget.name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg';
      var bytes = widget.bytes;
      if (!widget.isPdf) bytes = await Storage.normalisePhoto(bytes); // smaller, upright
      final r = await AiReader(settings.claudeApiKey).read(bytes, widget.isPdf ? media : 'image/jpeg');
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      setState(() {
        error = '$e';
        offerAi = !ai && widget.isPdf;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reading document'),
      content: SizedBox(
        width: 420,
        child: error == null
            ? Row(children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 20),
                Expanded(child: Text(status)),
              ])
            : Text(error!),
      ),
      actions: [
        if (error != null && offerAi) TextButton(onPressed: () => _run(ai: true), child: const Text('Try with Claude AI')),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(error == null ? 'Cancel' : 'Close')),
      ],
    );
  }
}

class ImportReviewScreen extends StatefulWidget {
  const ImportReviewScreen({super.key, required this.ctl, required this.result});
  final ReportController ctl;
  final ImportResult result;
  @override
  State<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

class _ImportReviewScreenState extends State<ImportReviewScreen> {
  Report get r => widget.ctl.report;
  ImportResult get res => widget.result;

  late final Set<String> keys = {
    for (final e in res.info.entries)
      if (r.v(e.key).trim().isEmpty) e.key,
  };
  late bool refs = r.references.isEmpty && res.references.isNotEmpty;
  late bool plants = r.powerPlants.isEmpty && res.powerPlants.isNotEmpty;
  late bool lights = r.lights.isEmpty && res.lights.isNotEmpty && r.type.hasLighting;
  late bool guys = r.guys.isEmpty && res.guys.isNotEmpty && r.type.hasGuyTension;
  final Set<int> defs = {};

  void _apply() {
    for (final k in keys) {
      r.info[k] = res.info[k]!;
    }
    if (refs) r.references.addAll(res.references.map((e) => Map<String, String>.from(e)));
    if (plants) r.powerPlants.addAll(res.powerPlants.map((e) => Map<String, String>.from(e)));
    if (lights) r.lights.addAll(res.lights.map((e) => Map<String, String>.from(e)));
    if (guys) r.guys.addAll(res.guys);
    for (final i in defs) {
      final d = res.deficiencies[i];
      r.deficiencies.add(Deficiency(
        uid: uuid.v4(),
        itemId: d.itemId,
        priority: Priority.fromCode(d.priority),
        description: d.description,
        recommendation: d.recommendation,
      ));
      r.answer(d.itemId).status = CheckStatus.insat;
    }
    widget.ctl.changed();
    final n = keys.length + (refs ? 1 : 0) + (plants ? 1 : 0) + (lights ? 1 : 0) + (guys ? 1 : 0) + defs.length;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$n items added to the report')));
  }

  Widget _table(String title, List<Map<String, String>> rows, bool value, ValueChanged<bool> on, {String? warn}) {
    return Card(
      child: CheckboxListTile(
        value: value,
        onChanged: (v) => setState(() => on(v ?? false)),
        title: Text('$title (${rows.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final row in rows) Text(row.values.where((v) => v.isNotEmpty).join(' · ')),
          if (warn != null) Text(warn, style: TextStyle(color: Colors.orange.shade800)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typeMismatch = res.towerType != null && res.towerType != r.type;
    return Scaffold(
      appBar: AppBar(
        title: Text('Found in document · ${res.source}'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FilledButton.icon(onPressed: _apply, icon: const Icon(Icons.check), label: const Text('Add selected')),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (typeMismatch)
          Card(
            color: Colors.orange.shade50,
            child: ListTile(
              leading: const Icon(Icons.warning_amber),
              title: Text('This document is for a ${res.towerType!.label} tower, but this report is ${r.type.label}.'),
            ),
          ),
        for (final n in res.notes) ListTile(leading: const Icon(Icons.info_outline), title: Text(n), dense: true),
        if (res.info.isNotEmpty) ...[
          Row(children: [
            Text('Fields', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            TextButton(onPressed: () => setState(() => keys.addAll(res.info.keys)), child: const Text('Select all')),
            TextButton(onPressed: () => setState(keys.clear), child: const Text('None')),
          ]),
          const Text('Fields that are already filled in are not selected, so nothing you typed is replaced by mistake.'),
          Card(
            child: Column(children: [
              for (final e in res.info.entries)
                CheckboxListTile(
                  dense: true,
                  value: keys.contains(e.key),
                  onChanged: (v) => setState(() => v == true ? keys.add(e.key) : keys.remove(e.key)),
                  title: Text('${_labelOf(e.key)}: ${e.value.replaceAll('\n', ', ')}'),
                  subtitle: r.v(e.key).isEmpty || r.v(e.key) == e.value
                      ? null
                      : Text('Now in report: ${r.v(e.key).replaceAll('\n', ', ')}',
                          style: TextStyle(color: Colors.orange.shade800)),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 8),
        if (res.references.isNotEmpty)
          _table('Reference documents', res.references, refs, (v) => refs = v,
              warn: r.references.isEmpty ? null : 'They will be added after the references already in the report.'),
        if (res.powerPlants.isNotEmpty) _table('Power plant', res.powerPlants, plants, (v) => plants = v),
        if (res.lights.isNotEmpty && r.type.hasLighting) _table('Tower lighting', res.lights, lights, (v) => lights = v),
        if (res.guys.isNotEmpty && r.type.hasGuyTension)
          _table(
              'Guy wire levels',
              [
                for (final g in res.guys)
                  {
                    'l': g.level,
                    'e': g.elevation == null ? '' : '${g.elevation} m',
                    'd': g.diameter,
                    'c': g.composition,
                    'it': g.initialTension == null ? '' : 'I.T. ${g.initialTension} kN',
                  }
              ],
              guys,
              (v) => guys = v),
        if (res.deficiencies.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Deficiencies from that report',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const Text('Tick the ones that are still present. They are added as deficiencies, without photos.'),
          Card(
            child: Column(children: [
              for (var i = 0; i < res.deficiencies.length; i++)
                CheckboxListTile(
                  value: defs.contains(i),
                  onChanged: (v) => setState(() => v == true ? defs.add(i) : defs.remove(i)),
                  title: Text('${res.deficiencies[i].itemId} (${res.deficiencies[i].priority}) ${res.deficiencies[i].description}'),
                  subtitle: Text([
                    res.deficiencies[i].recommendation,
                    checklistItems.where((c) => c.id == res.deficiencies[i].itemId).firstOrNull?.text ?? '',
                  ].where((s) => s.isNotEmpty).join('\n')),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 40),
      ]),
    );
  }
}
