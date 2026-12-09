import 'package:material_ui/material_ui.dart';

import '../data/checklist.dart';
import '../data/phrases.dart';
import '../models/report.dart';
import '../services/numbering.dart';
import '../services/storage.dart';
import 'controller.dart';
import 'info_section.dart';

/// Opens the deficiency editor. Creates a new deficiency for [itemId] when [d] is null.
Future<void> editDeficiency(BuildContext context, ReportController ctl, {Deficiency? d, String? itemId}) async {
  final isNew = d == null;
  final def = d ?? Deficiency(uid: uuid.v4(), itemId: itemId ?? '14.1');
  if (isNew) {
    final starter = starterPhrases[def.itemId];
    if (starter != null && starter.isNotEmpty) def.priority = Priority.fromCode(starter.first.$3);
  }
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => DeficiencyEditor(ctl: ctl, d: def, isNew: isNew)),
  );
  if (saved == true && isNew) {
    ctl.report.deficiencies.add(def);
    ctl.report.answer(def.itemId).status = CheckStatus.insat;
  }
  ctl.changed();
}

class DeficiencySection extends StatelessWidget {
  const DeficiencySection({super.key, required this.ctl});
  final ReportController ctl;

  @override
  Widget build(BuildContext context) {
    final list = numberDeficiencies(ctl.report);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addDef',
        onPressed: () async {
          final item = await pickChecklistItem(context, ctl);
          if (item != null && context.mounted) await editDeficiency(context, ctl, itemId: item);
        },
        icon: const Icon(Icons.add),
        label: const Text('Add deficiency'),
      ),
      body: list.isEmpty
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No deficiencies yet. Mark a checklist item "Insat" or tap "Add deficiency".',
                  textAlign: TextAlign.center),
            ))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
              for (final n in list)
                Card(
                  child: InkWell(
                    onTap: () => editDeficiency(context, ctl, d: n.deficiency),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 64,
                          child: Column(children: [
                            Text(n.number, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 6),
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: priorityColor(n.deficiency.priority),
                              child: Text(n.deficiency.priority.code,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ]),
                        ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.deficiency.description.isEmpty ? '(no description)' : n.deficiency.description,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(n.deficiency.recommendation, style: TextStyle(color: Colors.grey.shade700)),
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, runSpacing: 6, children: [
                              for (final p in n.deficiency.photos) PhotoThumb(ctl.photoFile(p), size: 64),
                              if (n.deficiency.photos.isEmpty)
                                const Chip(avatar: Icon(Icons.no_photography, size: 16), label: Text('No photo')),
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
            ]),
    );
  }
}

Future<String?> pickChecklistItem(BuildContext context, ReportController ctl) {
  return showDialog<String>(
    context: context,
    builder: (c) {
      var q = '';
      return StatefulBuilder(builder: (c, set) {
        final items = checklistItems
            .where((i) => i.appliesTo.contains(ctl.report.type))
            .where((i) => q.isEmpty || '${i.id} ${i.text}'.toLowerCase().contains(q.toLowerCase()))
            .toList();
        return AlertDialog(
          title: const Text('Which checklist item?'),
          content: SizedBox(
            width: 640,
            height: 480,
            child: Column(children: [
              TextField(
                autofocus: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search (e.g. grounding, 8.8)'),
                onChanged: (s) => set(() => q = s),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(children: [
                  for (final i in items)
                    ListTile(
                      dense: true,
                      leading: Text(i.id, style: const TextStyle(fontWeight: FontWeight.bold)),
                      title: Text(i.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(checklistCategories[i.category] ?? ''),
                      onTap: () => Navigator.pop(c, i.id),
                    ),
                ]),
              ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel'))],
        );
      });
    },
  );
}

class DeficiencyEditor extends StatefulWidget {
  const DeficiencyEditor({super.key, required this.ctl, required this.d, required this.isNew});
  final ReportController ctl;
  final Deficiency d;
  final bool isNew;
  @override
  State<DeficiencyEditor> createState() => _DeficiencyEditorState();
}

class _DeficiencyEditorState extends State<DeficiencyEditor> {
  Deficiency get d => widget.d;
  int _rev = 0; // forces the text fields to take phrase values

  void _usePhrase((String, String, String) p) {
    setState(() {
      d.description = p.$1;
      d.recommendation = p.$2;
      d.priority = Priority.fromCode(p.$3);
      _rev++;
    });
  }

  Future<void> _addPhotos() async {
    final picked = await pickPhotos(context);
    for (final b in picked) {
      final rel = await widget.ctl.addPhotoBytes(b);
      setState(() => d.photos.add(rel));
    }
    if (!widget.isNew) widget.ctl.changed(rebuild: false);
  }

  @override
  Widget build(BuildContext context) {
    final item = checklistItems.where((i) => i.id == d.itemId).firstOrNull;
    final phrases = starterPhrases[d.itemId] ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'New deficiency' : 'Edit deficiency'),
        actions: [
          if (!widget.isNew)
            IconButton(
              tooltip: 'Delete deficiency',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                widget.ctl.report.deficiencies.remove(d);
                for (final p in d.photos) {
                  await widget.ctl.deletePhotoFile(p);
                }
                if (context.mounted) Navigator.pop(context, false);
              },
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Item ${d.itemId}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(item?.text ?? ''),
          trailing: TextButton(
            onPressed: () async {
              final id = await pickChecklistItem(context, widget.ctl);
              if (id != null) setState(() => d.itemId = id);
            },
            child: const Text('Change'),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Priority', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in Priority.values)
            ChoiceChip(
              selected: d.priority == p,
              avatar: CircleAvatar(backgroundColor: priorityColor(p), radius: 8),
              label: Text('${p.code} – ${p.label}', style: const TextStyle(fontSize: 15)),
              onSelected: (_) => setState(() => d.priority = p),
            ),
        ]),
        const SizedBox(height: 16),
        if (phrases.isNotEmpty) ...[
          const Text('Common wording (tap to use)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final p in phrases)
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: ListTile(
                dense: true,
                title: Text(p.$1),
                subtitle: Text(p.$2),
                trailing: Text(p.$3, style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () => _usePhrase(p),
              ),
            ),
          const SizedBox(height: 12),
        ],
        EditText(
          key: ValueKey('desc$_rev'),
          label: 'Description',
          lines: 4,
          value: d.description,
          onChanged: (v) => d.description = v,
        ),
        const SizedBox(height: 12),
        EditText(
          key: ValueKey('rec$_rev'),
          label: 'Recommendation',
          lines: 4,
          value: d.recommendation,
          onChanged: (v) => d.recommendation = v,
        ),
        const SizedBox(height: 16),
        Row(children: [
          const Text('Photos', style: TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          FilledButton.tonalIcon(onPressed: _addPhotos, icon: const Icon(Icons.add_a_photo), label: const Text('Add photos')),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in d.photos)
            PhotoThumb(
              widget.ctl.photoFile(p),
              size: 140,
              onRemove: () async {
                setState(() => d.photos.remove(p));
                await widget.ctl.deletePhotoFile(p);
              },
            ),
        ]),
      ]),
    );
  }
}
