import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/fields.dart';
import 'controller.dart';

/// Text field that keeps its own controller, so typing is never interrupted by rebuilds.
class EditText extends StatefulWidget {
  const EditText({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.suffix,
    this.lines = 1,
    this.number = false,
    this.width,
    this.trailing,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final String? label, hint, suffix;
  final int lines;
  final bool number;
  final double? width;
  final Widget? trailing;
  @override
  State<EditText> createState() => _EditTextState();
}

class _EditTextState extends State<EditText> {
  late final TextEditingController c = TextEditingController(text: widget.value);
  final focus = FocusNode();

  @override
  void didUpdateWidget(EditText old) {
    super.didUpdateWidget(old);
    // Never rewrite the text while the user is typing in this field.
    if (!focus.hasFocus && widget.value != c.text) c.text = widget.value;
  }

  @override
  void dispose() {
    focus.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = TextField(
      controller: c,
      focusNode: focus,
      minLines: widget.lines > 1 ? 2 : 1,
      maxLines: widget.lines,
      keyboardType: widget.number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : (widget.lines > 1 ? TextInputType.multiline : TextInputType.text),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        suffixText: widget.suffix,
        suffixIcon: widget.trailing,
      ),
      onChanged: widget.onChanged,
    );
    return widget.width == null ? f : SizedBox(width: widget.width, child: f);
  }
}

class InfoSection extends StatelessWidget {
  const InfoSection({super.key, required this.ctl});
  final ReportController ctl;

  @override
  Widget build(BuildContext context) {
    final r = ctl.report;
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final g in infoGroups.where((g) => g.appliesTo(r.type)))
        _Card(title: g.title, children: [
          Wrap(spacing: 12, runSpacing: 14, children: [
            for (final f in g.fields.where((f) => f.appliesTo(r.type))) _field(context, f),
          ]),
        ]),
      _Card(title: 'Reference documents and drawings', children: [
        RowsEditor(ctl: ctl, rows: r.references, cols: referenceCols, addLabel: 'Add document'),
      ]),
      _Card(title: 'Power plant', children: [
        RowsEditor(ctl: ctl, rows: r.powerPlants, cols: powerPlantCols, addLabel: 'Add power plant'),
      ]),
      if (r.type.hasLighting)
        _Card(title: 'Tower lighting system', children: [
          RowsEditor(ctl: ctl, rows: r.lights, cols: lightCols, addLabel: 'Add light'),
        ]),
    ]);
  }

  Widget _field(BuildContext context, FieldDef f) {
    final r = ctl.report;
    void set(String v) {
      r.info[f.key] = v;
      // Title changes show in the app bar.
      ctl.changed(rebuild: f.key == 'siteCode' || f.key == 'siteName');
    }

    final width = f.kind == FieldKind.multiline ? 420.0 : 260.0;
    switch (f.kind) {
      case FieldKind.yesNo:
        return SizedBox(
          width: width,
          child: InputDecorator(
            decoration: InputDecoration(labelText: f.label),
            child: SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: const [ButtonSegment(value: 'Yes', label: Text('Yes')), ButtonSegment(value: 'No', label: Text('No'))],
              selected: {if (r.v(f.key).isNotEmpty) r.v(f.key)},
              onSelectionChanged: (s) {
                r.info[f.key] = s.isEmpty ? '' : s.first;
                ctl.changed();
              },
            ),
          ),
        );
      case FieldKind.date:
        final d = DateTime.tryParse(r.v(f.key));
        return SizedBox(
          width: width,
          child: InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: d ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                r.info[f.key] = DateFormat('yyyy-MM-dd').format(picked);
                ctl.changed();
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: f.label, suffixIcon: const Icon(Icons.calendar_month)),
              child: Text(d == null ? 'Tap to choose' : DateFormat('MMMM d, yyyy').format(d)),
            ),
          ),
        );
      case FieldKind.choice:
        return EditText(
          key: ValueKey(f.key),
          width: width,
          label: f.label,
          value: r.v(f.key),
          onChanged: set,
          trailing: PopupMenuButton<String>(
            icon: const Icon(Icons.arrow_drop_down),
            onSelected: (v) {
              r.info[f.key] = v;
              ctl.changed();
            },
            itemBuilder: (_) => [for (final c in f.choices) PopupMenuItem(value: c, child: Text(c))],
          ),
        );
      default:
        return EditText(
          key: ValueKey(f.key),
          width: width,
          label: f.label,
          hint: f.hint,
          suffix: f.suffix.isEmpty ? null : f.suffix,
          lines: f.kind == FieldKind.multiline ? 3 : 1,
          number: f.kind == FieldKind.number,
          value: r.v(f.key),
          onChanged: set,
        );
    }
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ...children,
          ]),
        ),
      );
}

/// Editor for a small repeating table (references, power plants, lights).
class RowsEditor extends StatelessWidget {
  const RowsEditor({super.key, required this.ctl, required this.rows, required this.cols, required this.addLabel});
  final ReportController ctl;
  final List<Map<String, String>> rows;
  final List<(String, String)> cols;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < rows.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final (k, label) in cols)
                  EditText(
                    key: ValueKey('${identityHashCode(rows[i])}-$k'),
                    width: cols.length > 3 ? 180 : 260,
                    label: label,
                    value: rows[i][k] ?? '',
                    onChanged: (v) {
                      rows[i][k] = v;
                      ctl.changed(rebuild: false);
                    },
                  ),
              ]),
            ),
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                rows.removeAt(i);
                ctl.changed();
              },
            ),
          ]),
        ),
      TextButton.icon(
        onPressed: () {
          rows.add({});
          ctl.changed();
        },
        icon: const Icon(Icons.add),
        label: Text(addLabel),
      ),
    ]);
  }
}
