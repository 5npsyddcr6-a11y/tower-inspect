import 'dart:math';

import '../models/report.dart';

/// CAN/CSA S37-24 checks used in the measurement section.
///
/// Verticality: offset between two elevations must not exceed 1/500 (H:V).
/// Twist: max 0.5° per 3 m between two elevations, and max 5.0° overall.
/// Guy tension at anchor: existing guys -10% to +10%, new guys -5% to +15%
/// of the required tension corrected for ambient temperature.
class VertResult {
  final VertRow row;
  final double? allowedTotal; // mm
  final double? relative; // mm, w.r.t. the level below
  final double? allowedRelative; // mm
  final double? twistAllowedTotal; // deg
  final double? twistRelative; // deg
  final double? twistAllowedRelative; // deg
  VertResult(this.row, this.allowedTotal, this.relative, this.allowedRelative, this.twistAllowedTotal,
      this.twistRelative, this.twistAllowedRelative);

  bool get totalFails => _gt(row.displacement, allowedTotal);
  bool get relativeFails => _gt(relative, allowedRelative);
  bool get twistTotalFails => _gt(row.twist?.abs(), twistAllowedTotal);
  bool get twistRelativeFails => _gt(twistRelative?.abs(), twistAllowedRelative);
  bool get verticalityFails => totalFails || relativeFails;
  bool get twistFails => twistTotalFails || twistRelativeFails;
}

bool _gt(double? a, double? b) => a != null && b != null && a > b + 1e-9;

double _round(double v, int d) {
  final m = pow(10, d);
  return (v * m).round() / m;
}

/// Rows must be given top to bottom, as in the report. The base (elevation 0) is implied.
List<VertResult> computeVerticality(List<VertRow> rows) {
  final res = <VertResult>[];
  for (var i = 0; i < rows.length; i++) {
    final r = rows[i];
    final below = i + 1 < rows.length ? rows[i + 1] : null;
    final e = r.elevation;
    final eBelow = below?.elevation ?? 0;
    double? allowedTotal, allowedRel, rel, twAllowedTotal, twRel, twAllowedRel;
    if (e != null) {
      allowedTotal = (e * 1000 / 500).roundToDouble();
      allowedRel = ((e - eBelow) * 1000 / 500).roundToDouble();
      twAllowedTotal = _round(min(5.0, e / 3 * 0.5), 1);
      twAllowedRel = _round(min(5.0, (e - eBelow) / 3 * 0.5), 1);
    }
    if (r.displacement != null && r.direction != null) {
      final x1 = r.displacement! * cos(r.direction! * pi / 180);
      final y1 = r.displacement! * sin(r.direction! * pi / 180);
      double x0 = 0, y0 = 0;
      if (below != null && below.displacement != null && below.direction != null) {
        x0 = below.displacement! * cos(below.direction! * pi / 180);
        y0 = below.displacement! * sin(below.direction! * pi / 180);
      }
      rel = sqrt(pow(x1 - x0, 2) + pow(y1 - y0, 2)).roundToDouble();
    } else if (r.displacement != null && below == null) {
      rel = r.displacement;
    }
    if (r.twist != null) {
      twRel = _round(r.twist! - (below?.twist ?? 0), 1);
    }
    res.add(VertResult(r, allowedTotal, rel, allowedRel, twAllowedTotal, twRel, twAllowedRel));
  }
  return res;
}

class GuyCell {
  final double? specified10;
  final double? measured;
  final double? required;
  final double? diffPct;
  final bool fails;
  GuyCell(this.specified10, this.measured, this.required, this.diffPct, this.fails);
}

(double, double) guyTolerance(bool isNew) => isNew ? (-5.0, 15.0) : (-10.0, 10.0);

List<GuyCell> computeGuyRow(GuyRow g) {
  final (lo, hi) = guyTolerance(g.isNew);
  return List.generate(3, (i) {
    final m = g.measured[i];
    final r = g.required[i];
    double? diff;
    var fails = false;
    if (m != null && r != null && r != 0) {
      diff = (m - r) / r * 100;
      fails = diff < lo - 1e-9 || diff > hi + 1e-9;
    }
    return GuyCell(g.specified10[i], m, r, diff, fails);
  });
}

bool anyVerticalityFails(List<VertRow> rows) => computeVerticality(rows).any((r) => r.verticalityFails);
bool anyTwistFails(List<VertRow> rows) => computeVerticality(rows).any((r) => r.twistFails);
bool anyGuyFails(List<GuyRow> rows) => rows.any((g) => computeGuyRow(g).any((c) => c.fails));
