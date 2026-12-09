import 'package:material_ui/material_ui.dart';

import '../models/report.dart';
import '../services/calc.dart';
import 'controller.dart';
import 'info_section.dart';

double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
String _fmt(double? d, [int dp = 0]) => d == null ? '' : d.toStringAsFixed(dp);

class MeasurementsSection extends StatelessWidget {
  const MeasurementsSection({super.key, required this.ctl});
  final ReportController ctl;

  @override
  Widget build(BuildContext context) {
    final r = ctl.report;
    final res = computeVerticality(r.verticality);
    final twist = r.type.hasTwist;
    final vFails = res.any((x) => x.verticalityFails);
    final tFails = twist && res.any((x) => x.twistFails);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Verticality${twist ? ' and twist' : ''}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text('Enter one row per level, from the top down. The base is 0. Allowed values and the red flags are '
          'calculated with CSA S37-24 (1/500 for verticality, 0.5° per 3 m and 5° max for twist).'),
      const SizedBox(height: 12),
      for (var i = 0; i < r.verticality.length; i++) _vertRow(context, r.verticality[i], res[i], i, twist),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () {
            r.verticality.add(VertRow());
            ctl.changed();
          },
          icon: const Icon(Icons.add),
          label: const Text('Add level'),
        ),
      ),
      _verdict(vFails, 'Verticality'),
      if (twist) _verdict(tFails, 'Twist'),
      const SizedBox(height: 8),
      EditText(
        label: 'Verticality note (printed under the table)',
        lines: 3,
        value: r.verticalityNote,
        onChanged: (v) {
          r.verticalityNote = v;
          ctl.changed(rebuild: false);
        },
      ),
      if (twist) ...[
        const SizedBox(height: 8),
        EditText(
          label: 'Twist note',
          lines: 2,
          value: r.twistNote,
          onChanged: (v) {
            r.twistNote = v;
            ctl.changed(rebuild: false);
          },
        ),
      ],
      if (r.type.hasGuyTension) ...[
        const Divider(height: 40),
        Text('Guy wire tension', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('One row per guy level (two rows when there is a torque arm: Right and Left). '
            'Tolerance: existing guys -10% to +10%, new guys -5% to +15% of the required tension at ambient temperature.'),
        const SizedBox(height: 12),
        for (final g in r.guys) _guyRow(context, g),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              final last = r.guys.isEmpty ? null : r.guys.last;
              r.guys.add(GuyRow(
                  diameter: last?.diameter ?? '', composition: last?.composition ?? '', isNew: last?.isNew ?? false));
              ctl.changed();
            },
            icon: const Icon(Icons.add),
            label: const Text('Add guy level'),
          ),
        ),
        _verdict(anyGuyFails(r.guys), 'Guy tension'),
        const SizedBox(height: 8),
        EditText(
          label: 'Guy tension note',
          lines: 2,
          value: r.guyNote,
          onChanged: (v) {
            r.guyNote = v;
            ctl.changed(rebuild: false);
          },
        ),
      ],
      const SizedBox(height: 40),
    ]);
  }

  Widget _verdict(bool fails, String what) => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: fails ? Colors.red.shade50 : Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(children: [
          Icon(fails ? Icons.error : Icons.check_circle, color: fails ? Colors.red : Colors.green),
          const SizedBox(width: 8),
          Text(fails ? '$what does not comply with CAN/CSA S37-24' : '$what complies with CAN/CSA S37-24',
              style: TextStyle(fontWeight: FontWeight.bold, color: fails ? Colors.red.shade800 : Colors.green.shade800)),
        ]),
      );

  Widget _out(String label, String value, {bool bad = false}) => Container(
        width: 110,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: bad ? Colors.red.shade100 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11)),
          Text(value.isEmpty ? '–' : value,
              style: TextStyle(fontWeight: FontWeight.bold, color: bad ? Colors.red.shade800 : null)),
        ]),
      );

  Widget _numField(String key, String label, double? v, void Function(double?) set, {String? suffix, double width = 110}) =>
      EditText(
        key: ValueKey(key),
        width: width,
        label: label,
        suffix: suffix,
        number: true,
        value: v == null ? '' : _fmt(v, v == v.roundToDouble() ? 0 : 2),
        onChanged: (s) {
          set(_num(s));
          ctl.changed();
        },
      );

  Widget _vertRow(BuildContext context, VertRow v, VertResult x, int i, bool twist) {
    final k = identityHashCode(v);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              EditText(
                key: ValueKey('$k-level'),
                width: 80,
                label: 'Level',
                value: v.level,
                onChanged: (s) {
                  v.level = s;
                  ctl.changed(rebuild: false);
                },
              ),
              _numField('$k-el', 'Elevation', v.elevation, (d) => v.elevation = d, suffix: 'm'),
              _numField('$k-disp', 'Displacement', v.displacement, (d) => v.displacement = d, suffix: 'mm', width: 130),
              _numField('$k-dir', 'Direction', v.direction, (d) => v.direction = d, suffix: '°'),
              _out('Allowed (base)', _fmt(x.allowedTotal), bad: x.totalFails),
              _out('vs level below', _fmt(x.relative), bad: x.relativeFails),
              _out('Allowed (below)', _fmt(x.allowedRelative)),
              if (twist) ...[
                _numField('$k-tw', 'Twist', v.twist, (d) => v.twist = d, suffix: '°'),
                _out('Allowed twist', _fmt(x.twistAllowedTotal, 1), bad: x.twistTotalFails),
                _out('Twist vs below', _fmt(x.twistRelative, 1), bad: x.twistRelativeFails),
                _out('Allowed (below)', _fmt(x.twistAllowedRelative, 1)),
              ],
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              ctl.report.verticality.removeAt(i);
              ctl.changed();
            },
          ),
        ]),
      ),
    );
  }

  Widget _guyRow(BuildContext context, GuyRow g) {
    final k = identityHashCode(g);
    final cells = computeGuyRow(g);
    final az = [ctl.report.v('leg1'), ctl.report.v('leg2'), ctl.report.v('leg3')];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                EditText(
                    key: ValueKey('$k-l'),
                    width: 80,
                    label: 'Level',
                    value: g.level,
                    onChanged: (s) {
                      g.level = s;
                      ctl.changed(rebuild: false);
                    }),
                _numField('$k-e', 'Elevation', g.elevation, (d) => g.elevation = d, suffix: 'm'),
                EditText(
                    key: ValueKey('$k-d'),
                    width: 120,
                    label: 'Diameter/grade',
                    value: g.diameter,
                    onChanged: (s) {
                      g.diameter = s;
                      ctl.changed(rebuild: false);
                    }),
                EditText(
                    key: ValueKey('$k-c'),
                    width: 100,
                    label: 'Composition',
                    value: g.composition,
                    onChanged: (s) {
                      g.composition = s;
                      ctl.changed(rebuild: false);
                    }),
                _numField('$k-it', 'I.T. at 10°C', g.initialTension, (d) => g.initialTension = d, suffix: 'kN', width: 130),
                DropdownButton<String>(
                  value: g.position,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('No torque arm')),
                    DropdownMenuItem(value: 'Right', child: Text('Right')),
                    DropdownMenuItem(value: 'Left', child: Text('Left')),
                  ],
                  onChanged: (s) {
                    g.position = s ?? '';
                    ctl.changed();
                  },
                ),
                FilterChip(
                  label: const Text('New guy'),
                  selected: g.isNew,
                  onSelected: (b) {
                    g.isNew = b;
                    ctl.changed();
                  },
                ),
              ]),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                ctl.report.guys.remove(g);
                ctl.changed();
              },
            ),
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                SizedBox(
                    width: 90,
                    child: Text('Azimuth ${az[i].isEmpty ? i + 1 : '${az[i]}°'}',
                        style: const TextStyle(fontWeight: FontWeight.bold))),
                _numField('$k-s$i', 'Specified 10°C', g.specified10[i], (d) => g.specified10[i] = d, suffix: 'kN', width: 140),
                _numField('$k-m$i', 'Measured', g.measured[i], (d) => g.measured[i] = d, suffix: 'kN', width: 120),
                _numField('$k-r$i', 'Required now', g.required[i], (d) => g.required[i] = d, suffix: 'kN', width: 130),
                _out('Difference', cells[i].diffPct == null ? '' : '${cells[i].diffPct!.toStringAsFixed(2)} %',
                    bad: cells[i].fails),
              ]),
            ),
        ]),
      ),
    );
  }
}
