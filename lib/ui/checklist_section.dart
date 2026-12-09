import 'package:material_ui/material_ui.dart';

import '../data/checklist.dart';
import '../models/report.dart';
import 'controller.dart';
import 'deficiency_section.dart';
import 'info_section.dart';

class ChecklistSection extends StatefulWidget {
  const ChecklistSection({super.key, required this.ctl});
  final ReportController ctl;
  @override
  State<ChecklistSection> createState() => _ChecklistSectionState();
}

class _ChecklistSectionState extends State<ChecklistSection> {
  bool showNotApplicable = false;
  ReportController get ctl => widget.ctl;

  bool _applies(ChecklistItem i) => i.appliesTo.contains(ctl.report.type);

  Future<void> _set(ChecklistItem item, CheckStatus s) async {
    final a = ctl.report.answer(item.id);
    a.status = a.status == s ? CheckStatus.none : s;
    ctl.changed();
    if (a.status == CheckStatus.insat && !ctl.report.deficiencies.any((d) => d.itemId == item.id)) {
      await editDeficiency(context, ctl, itemId: item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = ctl.report;
    final applicable = checklistItems.where(_applies).toList();
    final answered = applicable.where((i) => r.answer(i.id).status != CheckStatus.none).length;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$answered of ${applicable.length} items answered',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: applicable.isEmpty ? 0 : answered / applicable.length),
            ]),
          ),
          const SizedBox(width: 16),
          FilterChip(
            label: Text('Show items not used for ${r.type.label}'),
            selected: showNotApplicable,
            onSelected: (v) => setState(() => showNotApplicable = v),
          ),
        ]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          for (final cat in checklistCategories.entries) _category(cat.key, cat.value),
        ]),
      ),
    ]);
  }

  Widget _category(int id, String name) {
    final r = ctl.report;
    final items = checklistItems.where((i) => i.category == id && (showNotApplicable || _applies(i))).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final open = items.where((i) => _applies(i) && r.answer(i.id).status == CheckStatus.none).length;
    final insat = items.where((i) => r.answer(i.id).status == CheckStatus.insat).length;
    return Card(
      child: ExpansionTile(
        key: PageStorageKey('cat$id'),
        initiallyExpanded: open > 0,
        title: Text('$id. $name', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text([
          if (open > 0) '$open to answer' else 'All answered',
          if (insat > 0) '$insat insat',
        ].join(' · ')),
        trailing: open > 0
            ? TextButton(
                onPressed: () {
                  for (final i in items.where(_applies)) {
                    final a = r.answer(i.id);
                    if (a.status == CheckStatus.none) a.status = CheckStatus.sat;
                  }
                  ctl.changed();
                },
                child: const Text('Rest = Sat'),
              )
            : null,
        children: [for (final i in items) _item(i)],
      ),
    );
  }

  Widget _item(ChecklistItem i) {
    final a = ctl.report.answer(i.id);
    final applies = _applies(i);
    final defs = ctl.report.deficiencies.where((d) => d.itemId == i.id).length;
    Widget btn(CheckStatus s, String label, Color color) {
      final on = a.status == s;
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: SizedBox(
          width: 72,
          height: 44,
          child: on
              ? FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: color, padding: EdgeInsets.zero),
                  onPressed: () => _set(i, s),
                  child: Text(label))
              : OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _set(i, s),
                  child: Text(label)),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.shade300))),
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Opacity(
        opacity: applies ? 1 : 0.55,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(width: 44, child: Text(i.id, style: const TextStyle(fontWeight: FontWeight.bold))),
            Expanded(child: Text(i.text)),
            btn(CheckStatus.sat, 'Sat', const Color(0xFF43A047)),
            btn(CheckStatus.insat, 'Insat', const Color(0xFFE53935)),
            btn(CheckStatus.na, 'N/A', Colors.blueGrey),
          ]),
          if (a.status == CheckStatus.insat || a.obs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 44, top: 6),
              child: Row(children: [
                Expanded(
                  child: EditText(
                    key: ValueKey('obs${i.id}'),
                    hint: 'Observation (optional)',
                    value: a.obs,
                    onChanged: (v) {
                      a.obs = v;
                      ctl.changed(rebuild: false);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => editDeficiency(context, ctl, itemId: i.id),
                  icon: const Icon(Icons.add),
                  label: Text(defs == 0 ? 'Add deficiency' : '$defs ${defs > 1 ? 'deficiencies' : 'deficiency'} · add'),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
