import 'tower_type.dart';

enum CheckStatus { none, sat, insat, na }

/// Deficiency priority codes used by Medesa / CSA S37-24 reports.
enum Priority {
  s('S', 'Serious'),
  r('R', 'Repaired'),
  a('A', 'Immediate'),
  b('B', 'Near-term'),
  c('C', 'Low'),
  d('D', 'Monitoring');

  final String code;
  final String label;
  const Priority(this.code, this.label);
  static Priority fromCode(String c) =>
      Priority.values.firstWhere((p) => p.code == c, orElse: () => Priority.c);
}

class ChecklistAnswer {
  CheckStatus status;
  String obs;
  ChecklistAnswer({this.status = CheckStatus.none, this.obs = ''});
  Map<String, dynamic> toJson() => {'status': status.name, 'obs': obs};
  factory ChecklistAnswer.fromJson(Map<String, dynamic> j) => ChecklistAnswer(
      status: CheckStatus.values.byName(j['status'] ?? 'none'), obs: j['obs'] ?? '');
}

class Deficiency {
  String uid;
  String itemId; // checklist item, e.g. "4.2"
  Priority priority;
  String description;
  String recommendation;
  List<String> photos; // paths relative to the report folder
  Deficiency({
    required this.uid,
    required this.itemId,
    this.priority = Priority.c,
    this.description = '',
    this.recommendation = '',
    List<String>? photos,
  }) : photos = photos ?? [];
  Map<String, dynamic> toJson() => {
        'uid': uid,
        'itemId': itemId,
        'priority': priority.code,
        'description': description,
        'recommendation': recommendation,
        'photos': photos,
      };
  factory Deficiency.fromJson(Map<String, dynamic> j) => Deficiency(
        uid: j['uid'],
        itemId: j['itemId'],
        priority: Priority.fromCode(j['priority'] ?? 'C'),
        description: j['description'] ?? '',
        recommendation: j['recommendation'] ?? '',
        photos: List<String>.from(j['photos'] ?? []),
      );
}

class SitePhoto {
  String uid;
  String title;
  String subtitle;
  String? path;
  SitePhoto({required this.uid, required this.title, this.subtitle = '', this.path});
  Map<String, dynamic> toJson() => {'uid': uid, 'title': title, 'subtitle': subtitle, 'path': path};
  factory SitePhoto.fromJson(Map<String, dynamic> j) =>
      SitePhoto(uid: j['uid'], title: j['title'] ?? '', subtitle: j['subtitle'] ?? '', path: j['path']);
}

class VertRow {
  String level;
  double? elevation; // m
  double? displacement; // mm, total from the base
  double? direction; // azimuth, degrees
  double? twist; // degrees, total from the base (clockwise positive)
  VertRow({this.level = '', this.elevation, this.displacement, this.direction, this.twist});
  Map<String, dynamic> toJson() =>
      {'level': level, 'elevation': elevation, 'displacement': displacement, 'direction': direction, 'twist': twist};
  factory VertRow.fromJson(Map<String, dynamic> j) => VertRow(
        level: j['level'] ?? '',
        elevation: (j['elevation'] as num?)?.toDouble(),
        displacement: (j['displacement'] as num?)?.toDouble(),
        direction: (j['direction'] as num?)?.toDouble(),
        twist: (j['twist'] as num?)?.toDouble(),
      );
}

/// One guy wire level (one row per position when there is a torque arm).
class GuyRow {
  String level;
  double? elevation;
  String diameter; // e.g. 5/8 B.S.
  String composition; // e.g. 1 x 19
  double? initialTension; // kN at 10 °C, from the drawings
  String position; // '', 'Right', 'Left'
  bool isNew;
  // One value per anchor azimuth (3).
  List<double?> specified10; // tension at anchor at 10 °C
  List<double?> measured; // measured at ambient
  List<double?> required; // required at ambient
  GuyRow({
    this.level = '',
    this.elevation,
    this.diameter = '',
    this.composition = '',
    this.initialTension,
    this.position = '',
    this.isNew = false,
    List<double?>? specified10,
    List<double?>? measured,
    List<double?>? required,
  })  : specified10 = specified10 ?? [null, null, null],
        measured = measured ?? [null, null, null],
        required = required ?? [null, null, null];

  static List<double?> _l(dynamic v) =>
      v == null ? [null, null, null] : List<double?>.from((v as List).map((e) => (e as num?)?.toDouble()));
  Map<String, dynamic> toJson() => {
        'level': level,
        'elevation': elevation,
        'diameter': diameter,
        'composition': composition,
        'initialTension': initialTension,
        'position': position,
        'isNew': isNew,
        'specified10': specified10,
        'measured': measured,
        'required': required,
      };
  factory GuyRow.fromJson(Map<String, dynamic> j) => GuyRow(
        level: j['level'] ?? '',
        elevation: (j['elevation'] as num?)?.toDouble(),
        diameter: j['diameter'] ?? '',
        composition: j['composition'] ?? '',
        initialTension: (j['initialTension'] as num?)?.toDouble(),
        position: j['position'] ?? '',
        isNew: j['isNew'] ?? false,
        specified10: _l(j['specified10']),
        measured: _l(j['measured']),
        required: _l(j['required']),
      );
}

/// A row of a simple table (power plant, lighting, references).
typedef TableRowData = Map<String, String>;

class Report {
  String id;
  TowerType type;
  DateTime createdAt;
  DateTime updatedAt;

  /// Free text fields keyed by [FieldDef.key] (site, inspection, structure, shelter...).
  Map<String, String> info;
  List<TableRowData> references;
  List<TableRowData> powerPlants;
  List<TableRowData> lights;
  Map<String, ChecklistAnswer> checklist;
  List<Deficiency> deficiencies;
  List<SitePhoto> sitePhotos;
  String? coverPhoto;
  List<String> loadingPages; // Appendix 1 images
  List<VertRow> verticality;
  List<GuyRow> guys;
  String verticalityNote;
  String twistNote;
  String guyNote;

  Report({
    required this.id,
    required this.type,
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, String>? info,
    List<TableRowData>? references,
    List<TableRowData>? powerPlants,
    List<TableRowData>? lights,
    Map<String, ChecklistAnswer>? checklist,
    List<Deficiency>? deficiencies,
    List<SitePhoto>? sitePhotos,
    this.coverPhoto,
    List<String>? loadingPages,
    List<VertRow>? verticality,
    List<GuyRow>? guys,
    this.verticalityNote = '',
    this.twistNote = '',
    this.guyNote = '',
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now(),
        info = info ?? {},
        references = references ?? [],
        powerPlants = powerPlants ?? [],
        lights = lights ?? [],
        checklist = checklist ?? {},
        deficiencies = deficiencies ?? [],
        sitePhotos = sitePhotos ?? [],
        loadingPages = loadingPages ?? [],
        verticality = verticality ?? [],
        guys = guys ?? [];

  String v(String key) => info[key] ?? '';

  String get siteCode => v('siteCode');
  String get siteName => v('siteName');
  String get title => [siteCode, siteName].where((s) => s.isNotEmpty).join(' ');
  String get documentName =>
      '$siteCode - ${v('reportYear').isEmpty ? DateTime.now().year : v('reportYear')} CSA Inspection Report - ${type.fileLabel} - Medesa';

  ChecklistAnswer answer(String itemId) => checklist.putIfAbsent(itemId, () => ChecklistAnswer());

  Map<String, dynamic> toJson() => {
        'format': 1,
        'id': id,
        'type': type.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'info': info,
        'references': references,
        'powerPlants': powerPlants,
        'lights': lights,
        'checklist': checklist.map((k, a) => MapEntry(k, a.toJson())),
        'deficiencies': deficiencies.map((d) => d.toJson()).toList(),
        'sitePhotos': sitePhotos.map((p) => p.toJson()).toList(),
        'coverPhoto': coverPhoto,
        'loadingPages': loadingPages,
        'verticality': verticality.map((r) => r.toJson()).toList(),
        'guys': guys.map((r) => r.toJson()).toList(),
        'verticalityNote': verticalityNote,
        'twistNote': twistNote,
        'guyNote': guyNote,
      };

  static List<TableRowData> _rows(dynamic v) =>
      v == null ? [] : (v as List).map((e) => Map<String, String>.from(e as Map)).toList();

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: j['id'],
        type: TowerType.fromName(j['type']),
        createdAt: DateTime.tryParse(j['createdAt'] ?? ''),
        updatedAt: DateTime.tryParse(j['updatedAt'] ?? ''),
        info: Map<String, String>.from(j['info'] ?? {}),
        references: _rows(j['references']),
        powerPlants: _rows(j['powerPlants']),
        lights: _rows(j['lights']),
        checklist: (j['checklist'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, ChecklistAnswer.fromJson(v))),
        deficiencies: (j['deficiencies'] as List? ?? []).map((e) => Deficiency.fromJson(e)).toList(),
        sitePhotos: (j['sitePhotos'] as List? ?? []).map((e) => SitePhoto.fromJson(e)).toList(),
        coverPhoto: j['coverPhoto'],
        loadingPages: List<String>.from(j['loadingPages'] ?? []),
        verticality: (j['verticality'] as List? ?? []).map((e) => VertRow.fromJson(e)).toList(),
        guys: (j['guys'] as List? ?? []).map((e) => GuyRow.fromJson(e)).toList(),
        verticalityNote: j['verticalityNote'] ?? '',
        twistNote: j['twistNote'] ?? '',
        guyNote: j['guyNote'] ?? '',
      );
}
