import '../../models/report.dart';
import '../../models/tower_type.dart';

/// A deficiency found in an earlier report or document. Offered to the
/// inspector as "still present?" rather than copied blindly.
class ImportedDeficiency {
  String itemId;
  String priority;
  String description;
  String recommendation;
  ImportedDeficiency(this.itemId, this.priority, this.description, this.recommendation);
}

/// Values read from a PDF or the tower sheet, before the inspector accepts them.
class ImportResult {
  String source; // e.g. "Previous Medesa report" or "Claude AI"
  TowerType? towerType;
  final Map<String, String> info = {};
  final List<TableRowData> references = [];
  final List<TableRowData> powerPlants = [];
  final List<TableRowData> lights = [];
  final List<ImportedDeficiency> deficiencies = [];
  final List<GuyRow> guys = [];
  final List<String> notes = [];

  ImportResult(this.source);

  bool get isEmpty =>
      info.isEmpty && references.isEmpty && powerPlants.isEmpty && lights.isEmpty && deficiencies.isEmpty && guys.isEmpty;

  int get count =>
      info.length + references.length + powerPlants.length + lights.length + deficiencies.length + guys.length;
}
