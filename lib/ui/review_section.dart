import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/checklist.dart';
import '../models/report.dart';
import '../services/pdf_report.dart';
import 'controller.dart';

class _Issue {
  final String text;
  final bool blocking;
  const _Issue(this.text, {this.blocking = false});
}

class ReviewSection extends StatefulWidget {
  const ReviewSection({super.key, required this.ctl});
  final ReportController ctl;
  @override
  State<ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<ReviewSection> {
  bool busy = false;
  File? lastPdf;

  Report get r => widget.ctl.report;

  List<_Issue> _issues() {
    final out = <_Issue>[];
    for (final (k, label) in [
      ('siteCode', 'Site code'),
      ('siteName', 'Site name'),
      ('projectNo', 'Project no.'),
      ('inspectionDate', 'Inspection date'),
      ('reportDate', 'Report date'),
      ('inspectors', 'Inspectors'),
      ('preparedBy', 'Prepared by'),
      ('approvedBy', 'Approved by'),
      ('temperature', 'Temperature'),
    ]) {
      if (r.v(k).trim().isEmpty) out.add(_Issue('$label is empty', blocking: k == 'siteCode'));
    }
    final open = checklistItems
        .where((i) => i.appliesTo.contains(r.type) && r.answer(i.id).status == CheckStatus.none)
        .map((i) => i.id)
        .toList();
    if (open.isNotEmpty) {
      out.add(_Issue('${open.length} checklist items not answered (${open.take(8).join(', ')}${open.length > 8 ? '…' : ''})'));
    }
    for (final i in checklistItems) {
      if (r.answer(i.id).status == CheckStatus.insat && !r.deficiencies.any((d) => d.itemId == i.id)) {
        out.add(_Issue('Item ${i.id} is Insat but has no deficiency'));
      }
    }
    for (final d in r.deficiencies) {
      if (d.description.trim().isEmpty) out.add(_Issue('Deficiency on item ${d.itemId} has no description'));
      if (d.photos.isEmpty && d.itemId != '9.1' && d.itemId != '9.2' && d.itemId != '9.3') {
        out.add(_Issue('Deficiency on item ${d.itemId} has no photo'));
      }
    }
    final empty = r.sitePhotos.where((p) => p.path == null).length;
    if (empty > 0) out.add(_Issue('$empty site photo frames are empty (they will be left out)'));
    if (r.coverPhoto == null) out.add(const _Issue('No cover photo'));
    if (r.type.hasVerticality && r.verticality.every((v) => v.displacement == null)) {
      out.add(const _Issue('No verticality measurements entered'));
    }
    if (r.type.hasGuyTension && r.guys.isEmpty) out.add(const _Issue('No guy wire tension entered'));
    if (r.loadingPages.isEmpty) out.add(_Issue('Appendix 1 (${r.type.loadingTitle.toLowerCase()}) has no pages'));
    return out;
  }

  Future<void> _generate() async {
    setState(() => busy = true);
    try {
      await widget.ctl.save();
      final assets = await loadPdfAssets();
      final bytes = await ReportPdf(r, assets, (rel) async {
        final f = widget.ctl.photoFile(rel);
        return await f.exists() ? f.readAsBytes() : null;
      }).build();
      final name = '${r.documentName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.pdf';
      File out;
      if (isDesktop) {
        final loc = await getSaveLocation(suggestedName: name, acceptedTypeGroups: [
          const XTypeGroup(label: 'PDF', extensions: ['pdf'])
        ]);
        if (loc == null) return;
        out = File(loc.path);
      } else {
        final dir = await getApplicationDocumentsDirectory();
        out = File('${dir.path}/$name');
      }
      await out.writeAsBytes(bytes, flush: true);
      setState(() => lastPdf = out);
      await OpenFilex.open(out.path);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF failed: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final issues = _issues();
    final blocking = issues.any((i) => i.blocking);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Before generating', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      if (issues.isEmpty)
        const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('Everything is filled in.')),
      for (final i in issues)
        ListTile(
          dense: true,
          leading: Icon(i.blocking ? Icons.error : Icons.warning_amber,
              color: i.blocking ? Colors.red : Colors.orange.shade700),
          title: Text(i.text),
        ),
      const SizedBox(height: 16),
      Row(children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18)),
          onPressed: busy || blocking ? null : _generate,
          icon: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.picture_as_pdf),
          label: Text(busy ? 'Generating…' : 'Generate PDF report'),
        ),
        const SizedBox(width: 12),
        if (lastPdf != null)
          OutlinedButton.icon(
            onPressed: () => SharePlus.instance.share(ShareParams(files: [XFile(lastPdf!.path, mimeType: 'application/pdf')])),
            icon: const Icon(Icons.share),
            label: const Text('Share PDF'),
          ),
      ]),
      if (lastPdf != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Saved to ${lastPdf!.path}')),
      const SizedBox(height: 8),
      const Text('Warnings do not block the PDF. Photos are placed in fixed frames, four per page, '
          'so the layout is the same on every report.'),
    ]);
  }
}
