import '../models/report.dart';

class NumberedDeficiency {
  final Deficiency deficiency;
  final String number; // e.g. "4.2" or "4.2.1" when several share an item
  final int category;
  final int firstPhoto;
  NumberedDeficiency(this.deficiency, this.number, this.category, this.firstPhoto);

  String get photoRange {
    final n = deficiency.photos.length;
    if (n == 0) return '-';
    if (n == 1) return '$firstPhoto';
    return '$firstPhoto-${firstPhoto + n - 1}';
  }
}

int compareItemIds(String a, String b) {
  final pa = a.split('.').map((s) => int.tryParse(s) ?? 0).toList();
  final pb = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
  }
  return pa.length.compareTo(pb.length);
}

/// Sorts deficiencies by checklist item, gives each its number the way the
/// reports do (2.2.1, 2.2.2 when an item has several) and numbers the photos.
List<NumberedDeficiency> numberDeficiencies(Report r) {
  final indexed = r.deficiencies.asMap().entries.toList()
    ..sort((a, b) {
      final c = compareItemIds(a.value.itemId, b.value.itemId);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
  final counts = <String, int>{};
  for (final d in r.deficiencies) {
    counts[d.itemId] = (counts[d.itemId] ?? 0) + 1;
  }
  final seen = <String, int>{};
  var photo = 1;
  final out = <NumberedDeficiency>[];
  for (final e in indexed) {
    final d = e.value;
    final k = (seen[d.itemId] ?? 0) + 1;
    seen[d.itemId] = k;
    final number = counts[d.itemId]! > 1 ? '${d.itemId}.$k' : d.itemId;
    final cat = int.tryParse(d.itemId.split('.').first) ?? 14;
    out.add(NumberedDeficiency(d, number, cat, photo));
    photo += d.photos.length;
  }
  return out;
}
