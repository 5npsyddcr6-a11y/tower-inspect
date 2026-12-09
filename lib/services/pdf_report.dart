import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/checklist.dart';
import '../models/report.dart';
import '../models/tower_type.dart';
import 'calc.dart';
import 'numbering.dart';

/// Fonts and logos needed to draw the report. Loaded from the app bundle in the
/// app, or from disk in tests.
class PdfAssets {
  final Uint8List regular, bold, italic;
  final Uint8List clientLogo, medesaLogo, groupLogo;
  PdfAssets({
    required this.regular,
    required this.bold,
    required this.italic,
    required this.clientLogo,
    required this.medesaLogo,
    required this.groupLogo,
  });
}

typedef PhotoLoader = Future<Uint8List?> Function(String relPath);

const _navy = PdfColor.fromInt(0xFF1B2A6B);
const _blue = PdfColor.fromInt(0xFF2F4B9B);
const _grey = PdfColor.fromInt(0xFFD9D9D9);
const _lightGrey = PdfColor.fromInt(0xFFF2F2F2);
const _red = PdfColor.fromInt(0xFFE53935);
const _redBg = PdfColor.fromInt(0xFFFFCDD2);
const _green = PdfColor.fromInt(0xFF2E7D32);

/// Number of pages before page "1" (cover, signatures, content table).
const _frontPages = 3;

const companyName = 'Medesa';
const companyAddress = ['3650, boul. L-P.-Normand', 'Trois-Rivières (Québec) G9B 0G2', 'www.medesa.ca'];

/// Fixed photo box: every photo is drawn in the same frame, whatever its size,
/// so nothing moves or resizes from one report to the next.
const _photoW = 245.0;
const _photoH = 184.0;

class ReportPdf {
  ReportPdf(this.r, this.assets, this.loadPhoto);
  final Report r;
  final PdfAssets assets;
  final PhotoLoader loadPhoto;

  final _images = <String, pw.ImageProvider>{};
  late final pw.ImageProvider _client = pw.MemoryImage(assets.clientLogo);
  late final pw.ImageProvider _medesa = pw.MemoryImage(assets.medesaLogo);
  late final pw.ImageProvider _group = pw.MemoryImage(assets.groupLogo);

  String v(String k, [String empty = '-']) => r.v(k).trim().isEmpty ? empty : r.v(k).trim();

  Future<void> _preload() async {
    final paths = <String>{
      ?r.coverPhoto,
      for (final d in r.deficiencies) ...d.photos,
      for (final p in r.sitePhotos) ?p.path,
      ...r.loadingPages,
    };
    for (final p in paths) {
      final b = await loadPhoto(p);
      if (b != null) _images[p] = pw.MemoryImage(b);
    }
  }

  Future<Uint8List> build() async {
    await _preload();
    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(assets.regular.buffer.asByteData()),
      bold: pw.Font.ttf(assets.bold.buffer.asByteData()),
      italic: pw.Font.ttf(assets.italic.buffer.asByteData()),
    ).copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 10.5, lineSpacing: 1.5));

    final doc = pw.Document(
      title: r.documentName,
      author: companyName,
      creator: 'Tower Inspect',
      subject: 'CSA Tower Inspection & Maintenance',
      theme: theme,
    );

    doc.addPage(_coverPage());
    doc.addPage(_framedPage(_signatures(), numbered: false));
    doc.addPage(_framedPage(_contentTable(), numbered: false));
    doc.addPage(pw.MultiPage(
      pageTheme: _pageTheme(),
      header: _header,
      footer: (c) => _footer(c, numbered: true),
      build: (c) => [
        ..._intro(),
        pw.NewPage(),
        ..._siteInfo(),
        pw.NewPage(),
        ..._loadingAndCriteria(),
        pw.NewPage(),
        ..._deficiencyList(),
        ..._deficiencyPhotos(),
        ..._sitePhotos(),
        if (r.type.hasMeasurements) ..._measurements(),
      ],
    ));
    // Wide tables are on landscape pages.
    if (r.type.hasVerticality) doc.addPage(_landscape(_verticalityReport()));
    if (r.type.hasGuyTension) doc.addPage(_landscape(_guyReport()));
    doc.addPage(_appendixCover('Appendix 1', r.type.loadingTitle));
    for (final p in r.loadingPages) {
      final im = _images[p];
      if (im != null) {
        doc.addPage(_framedPage(pw.Center(child: pw.Image(im, fit: pw.BoxFit.contain)), numbered: false));
      }
    }
    doc.addPage(_appendixCover('Appendix 2', 'Inspection checklist'));
    doc.addPage(pw.MultiPage(
      pageTheme: _pageTheme(),
      header: _header,
      footer: (c) => _footer(c, numbered: false),
      build: (c) => _checklist(),
    ));
    return doc.save();
  }

  // ---------------------------------------------------------------- frame

  pw.PageTheme _pageTheme({PdfPageFormat format = PdfPageFormat.letter}) => pw.PageTheme(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(54, 36, 54, 36),
      );

  pw.Widget _header(pw.Context c) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 14),
        padding: const pw.EdgeInsets.only(bottom: 4),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _navy, width: 0.8))),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Image(_client, height: 22),
          pw.Text(r.title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: _navy)),
        ]),
      );

  pw.Widget _footer(pw.Context c, {required bool numbered}) {
    final n = c.pageNumber - _frontPages;
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _navy, width: 0.8))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Image(_medesa, height: 16),
            pw.SizedBox(height: 2),
            pw.Text('Project N°: ${v('projectNo', '')}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
            pw.Text('Document: ${r.documentName}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
          ]),
        ),
        if (numbered && n > 0) pw.Text('Page | $n', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ]),
    );
  }

  pw.Page _framedPage(pw.Widget body, {required bool numbered}) => pw.Page(
        pageTheme: _pageTheme(),
        build: (c) => pw.Column(children: [
          _header(c),
          pw.Expanded(child: body),
          _footer(c, numbered: numbered),
        ]),
      );

  pw.MultiPage _landscape(List<pw.Widget> body) => pw.MultiPage(
        pageTheme: _pageTheme(format: PdfPageFormat.letter.landscape),
        header: _header,
        footer: (c) => _footer(c, numbered: true),
        build: (c) => body,
      );

  pw.Widget _h1(String text, {bool toc = true}) => pw.Header(
        level: 1,
        text: toc ? _cap(text) : null,
        title: toc ? _cap(text) : null,
        outlineStyle: PdfOutlineStyle.normal,
        decoration: const pw.BoxDecoration(),
        margin: const pw.EdgeInsets.only(top: 6, bottom: 8),
        padding: pw.EdgeInsets.zero,
        child: pw.Text(text.toUpperCase(),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy)),
      );

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();

  pw.Widget _bar(String text) => pw.Container(
        width: double.infinity,
        color: _navy,
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        margin: const pw.EdgeInsets.only(bottom: 10),
        alignment: pw.Alignment.center,
        child: pw.Text(text, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget _p(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: pw.Text(text, textAlign: pw.TextAlign.justify),
      );

  // ---------------------------------------------------------------- front pages

  String _date(String key) {
    final s = r.v(key);
    final d = DateTime.tryParse(s);
    return d == null ? (s.isEmpty ? '-' : s) : DateFormat('MMMM d, yyyy').format(d);
  }

  pw.Page _coverPage() {
    final cover = r.coverPhoto == null ? null : _images[r.coverPhoto!];
    return pw.Page(
      pageTheme: _pageTheme(),
      build: (c) => pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
          borderRadius: pw.BorderRadius.circular(14),
        ),
        padding: const pw.EdgeInsets.fromLTRB(36, 30, 36, 16),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Align(alignment: pw.Alignment.centerRight, child: pw.Image(_client, height: 70)),
          pw.SizedBox(height: 40),
          pw.Text(r.title, style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _navy)),
          pw.Divider(color: PdfColors.grey500, thickness: 0.6),
          pw.SizedBox(height: 6),
          pw.Text('Structure type: ${r.type.label}', style: const pw.TextStyle(fontSize: 12.5)),
          pw.Text('CSA Tower Inspection & Maintenance ${v('reportYear', '')}', style: const pw.TextStyle(fontSize: 12.5)),
          pw.SizedBox(height: 10),
          pw.Text('Inspection date: ${_date('inspectionDate')}', style: const pw.TextStyle(fontSize: 10.5)),
          pw.Text('Report date: ${_date('reportDate')}', style: const pw.TextStyle(fontSize: 10.5)),
          pw.SizedBox(height: 14),
          pw.Expanded(
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              pw.Expanded(
                child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Image(_medesa, height: 34),
                      for (final l in companyAddress) pw.Text(l, style: const pw.TextStyle(fontSize: 8.5)),
                      pw.SizedBox(height: 10),
                      pw.Text('Project no : ${v('projectNo', '')}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 8),
                      pw.Image(_group, height: 26),
                    ]),
              ),
              pw.SizedBox(width: 16),
              pw.Container(
                width: 230,
                height: 300,
                color: _lightGrey,
                child: cover == null ? pw.SizedBox() : pw.Image(cover, fit: pw.BoxFit.cover),
              ),
            ]),
          ),
          pw.SizedBox(height: 10),
          pw.Center(
              child: pw.Text('Document: ${r.documentName}',
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600))),
        ]),
      ),
    );
  }

  pw.Widget _signatures() {
    pw.Widget sig(String label, String name, String sub) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 50),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: 90),
            pw.SizedBox(width: 90, child: pw.Text(label)),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                pw.SizedBox(height: 34),
                pw.Divider(thickness: 0.6, color: PdfColors.black),
                pw.Text(name),
                if (sub.isNotEmpty) pw.Text(sub, style: const pw.TextStyle(fontSize: 9)),
              ]),
            ),
          ]),
        );
    return pw.Column(children: [
      pw.SizedBox(height: 60),
      sig('Prepared by:', v('preparedBy', ''), ''),
      sig('Approved by:', v('approvedBy', ''), v('approvedByLicence', '')),
      pw.Spacer(),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          for (final l in companyAddress) pw.Text(l, style: const pw.TextStyle(fontSize: 9)),
        ]),
      ),
      pw.SizedBox(height: 20),
    ]);
  }

  pw.Widget _contentTable() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('CONTENT TABLE', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy)),
        pw.SizedBox(height: 10),
        _Toc(_frontPages),
        pw.SizedBox(height: 24),
        pw.Text('Appendix 1 – ${r.type.loadingTitle}'),
        pw.SizedBox(height: 10),
        pw.Text('Appendix 2 – List of inspected items'),
      ]);

  pw.Page _appendixCover(String a, String title) => _framedPage(
        pw.Center(
          child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
            pw.Text(a, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _navy)),
            pw.SizedBox(height: 6),
            pw.Text(title, style: const pw.TextStyle(fontSize: 18, color: _navy)),
          ]),
        ),
        numbered: false,
      );

  // ---------------------------------------------------------------- body

  List<pw.Widget> _intro() {
    final client = v('client', 'Terrion');
    final owner = client.split('/').first.trim();
    return [
      _h1('Scope of work'),
      _p('$companyName was mandated by $owner to carry out a maintenance inspection of the telecommunications '
          'installations at ${client.contains('TELUS') ? 'Telus ' : ''}site ${r.title}. This inspection consists primarily of a '
          'visual review of the structures and installations specific to the site. This document presents the '
          'verifications and observations recorded during the inspection visit and provides an assessment of the '
          "site's condition. In addition, it outlines the required actions to correct the identified deficiencies "
          'and bring the installations into compliance with applicable standards.'),
      _h1('Limitation'),
      _p('However, this report must under no circumstances be considered as a guarantee of the structural integrity '
          'of the inspected structures and does not, in any way, constitute a verification of their design. '
          'Responsibility for the design and structural integrity rests with the design engineer and/or the engineer '
          'responsible for the most recent structural analysis.'),
      _h1('Reference documents and drawings'),
      _p('The documents and drawings used as references to carry out the maintenance inspection are listed below:'),
      if (r.references.isEmpty) _p('    -   No reference document available.'),
      for (final ref in r.references)
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 24, bottom: 8),
          child: pw.Table(columnWidths: const {0: pw.FixedColumnWidth(70), 1: pw.FlexColumnWidth()}, children: [
            pw.TableRow(children: [pw.Text('-  Document :'), pw.Text('«${ref['document'] ?? ''}»')]),
            pw.TableRow(children: [pw.Text('    By :'), pw.Text(ref['by'] ?? '')]),
            pw.TableRow(children: [pw.Text('    Dated:'), pw.Text(ref['dated'] ?? '')]),
          ]),
        ),
      _h1('Inspection data'),
      _kvTable([
        ('INSPECTION', null),
        ('Inspection date:', _date('inspectionDate')),
        ('Inspectors:', v('inspectors')),
        ('CLIMATIC CONDITIONS', null),
        ('Temperature:', r.v('temperature').isEmpty ? '-' : '${r.v('temperature')} °C'),
        ('Wind (Speed and direction):',
            [if (r.v('windSpeed').isNotEmpty) '${r.v('windSpeed')} km/h', r.v('windDirection')].where((s) => s.isNotEmpty).join(', ')),
        ('Weather condition:', v('weather')),
      ]),
    ];
  }

  pw.Widget _kvTable(List<(String, String?)> rows) => pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
        columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1)},
        children: [
          for (final (k, val) in rows)
            val == null
                ? pw.TableRow(decoration: const pw.BoxDecoration(color: _blue), children: [
                    pw.Padding(
                        padding: const pw.EdgeInsets.all(3),
                        child: pw.Text(k, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
                    pw.SizedBox(),
                  ])
                : pw.TableRow(children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text(k)),
                    pw.Padding(padding: const pw.EdgeInsets.all(3), child: pw.Text(val.isEmpty ? '-' : val)),
                  ]),
        ],
      );

  pw.Widget _cell(String t, {bool bold = false, PdfColor? color, pw.TextAlign align = pw.TextAlign.left, double size = 9, PdfColor? bg}) =>
      pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: pw.Text(t,
            textAlign: align,
            style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : null, color: color)),
      );

  pw.Widget _section(String t) => pw.Container(
        width: double.infinity,
        color: _blue,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: pw.Text(t, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9)),
      );

  List<pw.Widget> _siteInfo() {
    pw.TableRow pair(String a, String av, String b, String bv) => pw.TableRow(children: [
          _cell(a, bold: true),
          _cell(av),
          _cell(b, bold: true),
          _cell(bv),
        ]);
    final lat = r.type.usesDiameter;
    return [
      _h1('General site information'),
      _p('The following table presents the general characteristics of the inspected site. It provides a brief '
          'description of the installations.'),
      _bar('SITE INFORMATION'),
      _section('SITE COORDINATES'),
      pw.Table(columnWidths: const {
        0: pw.FixedColumnWidth(95),
        1: pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(95),
        3: pw.FlexColumnWidth()
      }, children: [
        pair('Site code:', v('siteCode'), 'Latitude:', v('latitude')),
        pair('Site name:', v('siteName'), 'Longitude:', v('longitude')),
        pair('Site address:', v('address'), 'Elevation (MSL):', r.v('elevationMsl').isEmpty ? '-' : '${r.v('elevationMsl')} m'),
      ]),
      if (r.type.hasStructure) ...[
        _section('STRUCTURE INFORMATION'),
        pw.Table(columnWidths: const {
          0: pw.FixedColumnWidth(95),
          1: pw.FlexColumnWidth(),
          2: pw.FixedColumnWidth(95),
          3: pw.FlexColumnWidth()
        }, children: [
          pair('Manufacturer:', v('manufacturer'), 'Construction year:', v('constructionYear')),
          pair('Structure type:', r.type.label, 'Structure height:', r.v('structureHeight').isEmpty ? '-' : '${r.v('structureHeight')} m'),
          pair('Cross section:', v('crossSection'), lat ? 'Top diameter:' : 'Top width (g/g):',
              _mm(lat ? 'topDiameter' : 'topWidth')),
          pair('Construction type:', v('constructionType'), lat ? 'Bottom diameter:' : 'Bottom width (g/g):',
              _mm(lat ? 'bottomDiameter' : 'bottomWidth')),
          pair('Anti-climb:', v('antiClimb'), '', ''),
          pair('Fall arrest type:', v('fallArrestType'), 'Compound fence:', v('compoundFence')),
        ]),
      ],
      _section('SHELTER INFORMATION'),
      pw.Table(columnWidths: const {
        0: pw.FixedColumnWidth(95),
        1: pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(95),
        3: pw.FlexColumnWidth()
      }, children: [
        pair('Shelter type:', v('shelterType'), '', ''),
        pair('Manufacturer:', v('shelterManufacturer'), 'Generator:', v('generator')),
        pair('Shelter size:', v('shelterSize'), 'AC manufacturer:', v('acManufacturer')),
      ]),
      pw.SizedBox(height: 10),
      _gridTable(['Power plant model', 'Current load', 'Battery type', '# of batteries', 'Year'],
          r.powerPlants.map((p) => [p['model'], p['load'], p['battery'], p['count'], p['year']]).toList()),
      if (r.type.hasLighting) ...[
        pw.SizedBox(height: 14),
        _bar('TOWER LIGHTING SYSTEM'),
        _gridTable(['Elevation', 'Light type', 'Vendor', 'Model'],
            r.lights.map((p) => [p['elevation'], p['type'], p['vendor'], p['model']]).toList()),
      ],
    ];
  }

  String _mm(String k) => r.v(k).isEmpty ? '-' : '${r.v(k)} mm';

  pw.Widget _gridTable(List<String> head, List<List<String?>> rows) {
    final data = rows.isEmpty ? [List.filled(head.length, '-')] : rows;
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
      children: [
        pw.TableRow(
            decoration: const pw.BoxDecoration(color: _lightGrey),
            children: [for (final h in head) _cell(h, bold: true, align: pw.TextAlign.center)]),
        for (final row in data)
          pw.TableRow(children: [
            for (final c in row) _cell((c == null || c.isEmpty) ? '-' : c, align: pw.TextAlign.center),
          ]),
      ],
    );
  }

  List<pw.Widget> _loadingAndCriteria() {
    final what = r.type == TowerType.rooftop ? 'rooftop' : 'tower';
    return [
      _h1(r.type.loadingTitle),
      _p('A field survey of the $what loading was conducted on site to validate and update the list of antennas '
          'installed on the $what. Accordingly, the table in appendix 1 lists the antennas and transmission lines '
          'recorded during the inspection visit.'),
      _h1('Criteria and requirements'),
      _p('All inspection work and verifications related to this project were carried out in accordance with the '
          'requirements of CAN/CSA S37-24, ${v('client', 'Terrion').split('/').first.trim()} standards, the recommendations of the various '
          'equipment manufacturers, and generally accepted industry practices.'),
      _p('Following the correction of the identified deficiencies by the contractor, $companyName certifies that the '
          'inspected site meets the specified requirements.'),
      _p('The items verified during the inspection visit are compiled in a checklist provided in Appendix 2. This '
          'checklist corresponds to the inspection form used on site to assess the condition of the site. As such, '
          'it forms the basis of this report and of the inspection itself. The intervention categories used to '
          'classify deficiencies are defined according to the following order of priority:'),
      for (final (code, text) in _priorityText)
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 18, bottom: 4),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('•  '),
            pw.Expanded(
              child: pw.RichText(
                  textAlign: pw.TextAlign.justify,
                  text: pw.TextSpan(children: [
                    pw.TextSpan(text: code, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                    pw.TextSpan(text: text),
                  ])),
            ),
          ]),
        ),
    ];
  }

  static const _priorityText = [
    ('S - Serious: ', 'Serious issue found on site during the time of inspection that need immediate action. This issue may cause service interruption, damage of property or pose a safety risk if not resolved immediately.'),
    ('R - Repaired: ', 'Repair - adjustment executed and fixed within the CSA inspection (no further action required).'),
    ('A - Immediate: ', 'Safety issues are deemed Priority A. Equipment/installation condition does not meet current code requirements. Due to the nature of the equipment/installation repair work is required shortly.'),
    ('B - Near-Term: ', 'Equipment/installation condition does not meet current code requirements but not priority. The condition of the equipment/installation warrants a near-term review and repair of the condition identified at the time of inspection.'),
    ('C - Low: ', 'Equipment/Installation condition does meet current S37-24 requirements. The condition of the equipment/installation warrants monitoring and/or repair as part of a regular maintenance program. It is recommended that the condition be addressed, reviewed, or repaired before the next CSA inspection.'),
    ('D - Monitoring: ', 'Condition that requires monitoring – No Action (Ex. Minor misalignment, corrosion, fencing, minor deterioration of grout, etc.) and to be re-evaluated next CSA inspection.'),
  ];

  List<pw.Widget> _deficiencyList() {
    final numbered = numberDeficiencies(r);
    const widths = {
      0: pw.FixedColumnWidth(40),
      1: pw.FixedColumnWidth(48),
      2: pw.FlexColumnWidth(5),
      3: pw.FlexColumnWidth(5),
      4: pw.FixedColumnWidth(36),
    };
    final rows = <pw.TableRow>[
      pw.TableRow(decoration: const pw.BoxDecoration(color: _blue), children: [
        _cell('N°', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
        _cell('Priority', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
        _cell('Description', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
        _cell('Recommendation', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
        _cell('# Photos', bold: true, color: PdfColors.white, align: pw.TextAlign.center, size: 8),
      ]),
    ];
    for (final cat in checklistCategories.entries) {
      rows.add(pw.TableRow(decoration: const pw.BoxDecoration(color: _grey), children: [
        _cell('${cat.key}.0', bold: true, align: pw.TextAlign.center),
        _cell(''),
        _cell(cat.value, bold: true),
        _cell(''),
        _cell(''),
      ]));
      final items = numbered.where((n) => n.category == cat.key).toList();
      if (items.isEmpty) {
        rows.add(pw.TableRow(children: [
          _cell(''),
          _cell(''),
          _cell('No deficiency for this category', color: PdfColors.grey700, size: 8.5),
          _cell(''),
          _cell(''),
        ]));
      }
      for (final n in items) {
        final pr = n.deficiency.priority;
        rows.add(pw.TableRow(children: [
          _cell(n.number, align: pw.TextAlign.center),
          _cell(pr.code,
              align: pw.TextAlign.center,
              bold: pr == Priority.s || pr == Priority.a,
              color: pr == Priority.s || pr == Priority.a ? _red : null),
          _cell(n.deficiency.description),
          _cell(n.deficiency.recommendation),
          _cell(n.photoRange, align: pw.TextAlign.center),
        ]));
      }
    }
    return [
      _h1('Deficiency list'),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
        columnWidths: widths,
        children: rows,
      ),
      pw.SizedBox(height: 6),
      pw.Text('Priority: S = Serious, R = Repaired, A = Immediate, B = Near-term, C = Low, D = Monitoring.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    ];
  }

  /// Fixed 2 x 2 photo grid. Every page holds exactly four frames.
  List<pw.Widget> _photoPages(String title, List<(String?, String, String)> photos, {required bool tocEntry}) {
    final out = <pw.Widget>[];
    for (var i = 0; i < photos.length; i += 4) {
      final chunk = photos.sublist(i, i + 4 > photos.length ? photos.length : i + 4);
      out.add(pw.NewPage());
      if (i == 0 && tocEntry) {
        out.add(pw.Header(
            level: 1,
            title: _cap(title),
            decoration: const pw.BoxDecoration(),
            margin: pw.EdgeInsets.zero,
            padding: pw.EdgeInsets.zero,
            child: pw.SizedBox()));
      }
      out.add(_bar(title));
      out.add(pw.GridView(
        crossAxisCount: 2,
        childAspectRatio: (_photoH + 40) / _photoW,
        mainAxisSpacing: 8,
        crossAxisSpacing: 14,
        children: [
          for (final (path, line1, line2) in chunk) _photoFrame(path, line1, line2),
        ],
      ));
    }
    return out;
  }

  pw.Widget _photoFrame(String? path, String line1, String line2) {
    final im = path == null ? null : _images[path];
    return pw.Column(children: [
      pw.Container(
        width: _photoW,
        height: _photoH,
        decoration: pw.BoxDecoration(color: _lightGrey, border: pw.Border.all(color: PdfColors.grey400, width: 0.4)),
        child: im == null
            ? pw.Center(child: pw.Text('No photo', style: const pw.TextStyle(color: PdfColors.grey600)))
            : pw.Image(im, fit: pw.BoxFit.contain, width: _photoW, height: _photoH),
      ),
      pw.SizedBox(height: 3),
      pw.Text(line1,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline, fontSize: 9.5)),
      if (line2.isNotEmpty)
        pw.Text(line2,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline, fontSize: 9.5)),
    ]);
  }

  List<pw.Widget> _deficiencyPhotos() {
    final list = <(String?, String, String)>[];
    for (final n in numberDeficiencies(r)) {
      for (var i = 0; i < n.deficiency.photos.length; i++) {
        list.add((n.deficiency.photos[i], 'Photo ${n.firstPhoto + i} - Deficiency ${n.number}', ''));
      }
    }
    if (list.isEmpty) return [];
    return _photoPages('DEFICIENCY PHOTOS', list, tocEntry: true);
  }

  String _subtitle(String s) => s
      .replaceAll('{leg1}', v('leg1', '1'))
      .replaceAll('{leg2}', v('leg2', '2'))
      .replaceAll('{leg3}', v('leg3', '3'));

  List<pw.Widget> _sitePhotos() {
    final list = [
      for (final p in r.sitePhotos.where((p) => p.path != null)) (p.path, p.title, _subtitle(p.subtitle)),
    ];
    if (list.isEmpty) return [];
    return _photoPages('SITE PHOTOS', list, tocEntry: true);
  }

  List<pw.Widget> _measurements() {
    final type = r.type;
    const title = 'Structural verticality and twist / guy wire tension (if applicable)';
    return [
      pw.NewPage(),
      _h1(title),
      _p('Measurements taken on site using a theodolite made it possible to determine the '
          "tower's verticality${type.hasTwist ? ' and twist' : ''} at various elevations."
          '${type.hasGuyTension ? ' In addition, the tension of the guy wires was evaluated using the oscillation method.' : ''}'
          ' The measured values and the applicable criteria are presented in this section of the report.'),
      if (type.hasStructure) ...[
        _bar('TOWER ORIENTATION'),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
          pw.Text('Leg 1: ${v('leg1')}°', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('Leg 2: ${v('leg2')}°', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('Leg 3: ${v('leg3')}°', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ]),
        pw.SizedBox(height: 12),
      ],
      pw.Text('STRUCTURAL VERTICALITY', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy)),
      _p("The following table presents the values obtained on site during the verification of the tower's "
          'verticality, compared with the requirements of the CAN/CSA S37-24 standard. According to the standard, '
          'the deviation of the vertical axis between two elevations of the structure must not exceed 1 in 500 (H:V).'),
      if (type.hasTwist) ...[
        pw.Text('STRUCTURAL TWIST', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy)),
        _p("The following table presents the values obtained on site during the verification of the structure's "
            'torsion, compared with the requirements of the CAN/CSA S37-24 standard. According to the standard, the '
            'horizontal torsion between two elevations must not exceed 0.5° per 3 m interval. In addition, the maximum '
            'torsion for the entire structure must be less than or equal to 5.0°. Measured torsion angles are '
            'considered positive in the clockwise direction.'),
      ],
      if (type.hasGuyTension) ...[
        pw.Text('GUY WIRE TENSION (IF APPLICABLE)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy)),
        _p("The following table presents the values obtained on site during the verification of the tower's guy "
            'wire tensions, compared with the requirements of the CAN/CSA S37-24 standard. According to the standard, '
            'the tensions of new guy wires must fall within a range of -5% to +15% of the initial anchor tension '
            'corrected for ambient temperature, while the tensions of existing guy wires must fall within a range of '
            '-10% to +10% of the initial anchor tension corrected for ambient temperature.'),
      ],
    ];
  }

  pw.Widget _verdict(bool fails) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 6),
        padding: const pw.EdgeInsets.all(4),
        color: fails ? _redBg : const PdfColor.fromInt(0xFFC8E6C9),
        child: pw.Text(
            fails ? 'DOES NOT COMPLY WITH CAN/CSA S37-24 STANDARD' : 'COMPLIES WITH CAN/CSA S37-24 STANDARD',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: fails ? _red : _green)),
      );

  pw.Widget _fieldNotes() => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Text(
              'Inspector: ${v('inspectors').split('\n').first}\nDate: ${_date('inspectionDate')}\n'
              'Wind direction: ${v('windDirection')}\nWind speed: ${v('windSpeed')} km/h\nTemperature: ${v('temperature')} °C',
              style: const pw.TextStyle(fontSize: 8.5)),
        ),
        pw.Text('${v('client', '')}\n${r.siteCode} - ${r.siteName}',
            textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 8.5)),
      ]);

  List<pw.Widget> _verticalityReport() {
    final res = computeVerticality(r.verticality);
    final twist = r.type.hasTwist;
    String f(double? d, [int dp = 0]) => d == null ? '' : d.toStringAsFixed(dp);
    pw.Widget c(String t, {bool bad = false, bool bold = false}) =>
        _cell(t, align: pw.TextAlign.center, bg: bad ? _redBg : null, color: bad ? _red : null, bold: bold || bad, size: 8.5);
    pw.Widget h(String t) => _cell(t, bold: true, color: PdfColors.white, align: pw.TextAlign.center, size: 7);
    final head = [
      'LEVEL',
      'ELEVATION (m)',
      'DISPLACEMENT TOTAL MEASURED FROM THE BASE (mm)',
      'MAXIMUM ALLOWED FROM THE BASE (mm)',
      'DIRECTION (azimuth °)',
      'MEASURED W.R.T. INFERIOR LEVEL (mm)',
      'MAXIMUM ALLOWED W.R.T. INFERIOR LEVEL (mm)',
      if (twist) ...[
        'TORSION TOTAL MEASURED FROM THE BASE (°)',
        'MAXIMUM ALLOWED FROM THE BASE (°)',
        'MEASURED W.R.T. INFERIOR LEVEL (°)',
        'MAXIMUM ALLOWED W.R.T. INFERIOR LEVEL (°)',
      ],
    ];
    final fails = res.any((x) => x.verticalityFails || (twist && x.twistFails));
    return [
      pw.Header(
          level: 1,
          title: twist ? 'Report – Verticality and twist' : 'Report – Verticality',
          decoration: const pw.BoxDecoration(),
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: pw.EdgeInsets.zero,
          child: pw.Text(twist ? 'REPORT – VERTICALITY AND TWIST' : 'REPORT – VERTICALITY',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy))),
      _bar(twist ? 'VERTICALITY AND HORIZONTAL TORSION OF TOWER' : 'VERTICALITY OF TOWER'),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
        columnWidths: const {0: pw.FixedColumnWidth(40), 1: pw.FixedColumnWidth(52)},
        defaultColumnWidth: const pw.FlexColumnWidth(),
        tableWidth: pw.TableWidth.max,
        children: [
          pw.TableRow(decoration: const pw.BoxDecoration(color: _blue), children: head.map(h).toList()),
          for (final x in res)
            pw.TableRow(children: [
              c(x.row.level, bold: true),
              c(f(x.row.elevation, 2)),
              c(f(x.row.displacement), bad: x.totalFails),
              c(f(x.allowedTotal)),
              c(f(x.row.direction)),
              c(f(x.relative), bad: x.relativeFails),
              c(f(x.allowedRelative)),
              if (twist) ...[
                c(f(x.row.twist, 1), bad: x.twistTotalFails),
                c(f(x.twistAllowedTotal, 1)),
                c(f(x.twistRelative, 1), bad: x.twistRelativeFails),
                c(f(x.twistAllowedRelative, 1)),
              ],
            ]),
        ],
      ),
      _verdict(fails),
      pw.SizedBox(height: 6),
      pw.Text('NOTE:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
      pw.Text(
          '1- According to the standard, the offset of the vertical axis between two elevations of the structure must not exceed 1 in 500 (H:V). '
          '${r.verticalityNote}',
          style: const pw.TextStyle(fontSize: 8.5)),
      if (twist)
        pw.Text(
            '2- According to the standard, the horizontal torsion between two elevations must not exceed 0.5° per 3 m interval. '
            'Additionally, the maximum torsion of the entire structure must be less than or equal to 5.0°. Clockwise is the positive rotation direction. '
            '${r.twistNote}',
            style: const pw.TextStyle(fontSize: 8.5)),
      pw.SizedBox(height: 24),
      _fieldNotes(),
    ];
  }

  List<pw.Widget> _guyReport() {
    String f(double? d, [int dp = 2]) => d == null ? '' : d.toStringAsFixed(dp);
    pw.Widget c(String t, {bool bad = false}) =>
        _cell(t, align: pw.TextAlign.center, bg: bad ? _redBg : null, color: bad ? _red : null, bold: bad, size: 8);
    pw.Widget h(String t) => _cell(t, bold: true, color: PdfColors.white, align: pw.TextAlign.center, size: 6.5);
    final az = [v('leg1', '1'), v('leg2', '2'), v('leg3', '3')];
    final head = [
      'LEVEL',
      'ELEV. (m)',
      'DIAMETER AND GRADE (po)',
      'COMPO- SITION',
      'I.T. AT 10°C (kN)',
      'POSITION',
      'TOLERANCE',
      for (var i = 0; i < 3; i++) ...[
        'AZ. ${az[i]}° SPECIFIED AT 10°C (kN)',
        'MEASURED (kN)',
        'REQUIRED (kN)',
        'DIFF. (%)',
      ],
    ];
    final fails = anyGuyFails(r.guys);
    return [
      pw.Header(
          level: 1,
          title: 'Report – Guy wire tension',
          decoration: const pw.BoxDecoration(),
          margin: const pw.EdgeInsets.only(bottom: 6),
          padding: pw.EdgeInsets.zero,
          child: pw.Text('REPORT – GUY WIRE TENSION',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy))),
      _bar('GUY WIRE TENSION'),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
        columnWidths: {
          0: const pw.FlexColumnWidth(26),
          1: const pw.FlexColumnWidth(30),
          2: const pw.FlexColumnWidth(42),
          3: const pw.FlexColumnWidth(32),
          4: const pw.FlexColumnWidth(30),
          5: const pw.FlexColumnWidth(30),
          6: const pw.FlexColumnWidth(48),
          for (var i = 0; i < 3; i++) ...{
            7 + i * 4: const pw.FlexColumnWidth(36),
            8 + i * 4: const pw.FlexColumnWidth(32),
            9 + i * 4: const pw.FlexColumnWidth(32),
            10 + i * 4: const pw.FlexColumnWidth(40),
          },
        },
        children: [
          pw.TableRow(decoration: const pw.BoxDecoration(color: _blue), children: head.map(h).toList()),
          for (final g in r.guys)
            () {
              final cells = computeGuyRow(g);
              final (lo, hi) = guyTolerance(g.isNew);
              return pw.TableRow(children: [
                c(g.level),
                c(f(g.elevation)),
                c(g.diameter),
                c(g.composition),
                c(f(g.initialTension)),
                c(g.position),
                c('${lo.toStringAsFixed(0)}% to ${hi.toStringAsFixed(0)}%'),
                for (final x in cells) ...[
                  c(f(x.specified10)),
                  c(f(x.measured), bad: x.fails),
                  c(f(x.required)),
                  c(x.diffPct == null ? '' : '${x.diffPct!.toStringAsFixed(2)}%', bad: x.fails),
                ],
              ]);
            }(),
        ],
      ),
      _verdict(fails),
      pw.SizedBox(height: 6),
      pw.Text('NOTE:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8)),
      pw.Text(
          '1- The «Pulse» method with 3 oscillations was used to measure the guy wires tension.\n'
          '2- «Right» or «Left» defines the position of the guy-wire in the case of a torque stabilizer, and is determined by an observer standing at the anchor and facing the structure.\n'
          '3- According to the standard, the tension of a new guy-wire at the anchor must be within an interval of -5% to +15% of the initial tension adjusted to the ambient temperature. '
          'The tension of an existing guy-wire at the anchor must be within an interval of -10% to +10% of the initial tension adjusted to the ambient temperature. ${r.guyNote}',
          style: const pw.TextStyle(fontSize: 8)),
      pw.SizedBox(height: 24),
      _fieldNotes(),
    ];
  }

  List<pw.Widget> _checklist() {
    final out = <pw.Widget>[
      pw.Center(
          child: pw.Text('MAINTENANCE INSPECTION CHECKLIST',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: _navy))),
      pw.SizedBox(height: 8),
    ];
    const widths = {
      0: pw.FixedColumnWidth(32),
      1: pw.FlexColumnWidth(),
      2: pw.FixedColumnWidth(26),
      3: pw.FixedColumnWidth(30),
      4: pw.FixedColumnWidth(26),
      5: pw.FixedColumnWidth(70),
    };
    for (final cat in checklistCategories.entries) {
      final rows = <pw.TableRow>[
        pw.TableRow(decoration: const pw.BoxDecoration(color: _blue), children: [
          _cell('Item', bold: true, color: PdfColors.white),
          _cell('${cat.key}. ${cat.value}', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
          _cell('Sat', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
          _cell('Insat', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
          _cell('N/A', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
          _cell('Obs', bold: true, color: PdfColors.white, align: pw.TextAlign.center),
        ]),
      ];
      for (final it in checklistItems.where((i) => i.category == cat.key)) {
        final a = r.checklist[it.id];
        var st = a?.status ?? CheckStatus.none;
        if (st == CheckStatus.none && !it.appliesTo.contains(r.type)) st = CheckStatus.na;
        rows.add(pw.TableRow(verticalAlignment: pw.TableCellVerticalAlignment.middle, children: [
          _cell(it.id, size: 8),
          _cell(it.text, size: 8),
          _cell(st == CheckStatus.sat ? 'X' : '', align: pw.TextAlign.center, size: 8),
          _cell(st == CheckStatus.insat ? 'X' : '', align: pw.TextAlign.center, size: 8, color: _red, bold: true),
          _cell(st == CheckStatus.na ? 'X' : '', align: pw.TextAlign.center, size: 8),
          _cell(a?.obs ?? '', size: 7.5),
        ]));
      }
      out.add(pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
        columnWidths: widths,
        children: rows,
      ));
      out.add(pw.SizedBox(height: 8));
    }
    return out;
  }
}

/// Content table whose page numbers start at 1 on the first body page.
class _Toc extends pw.StatelessWidget {
  _Toc(this.offset);
  final int offset;

  @override
  pw.Widget build(pw.Context context) {
    final outline = context.document.outline;
    return pw.Column(children: [
      for (final o in outline.outlines)
        if (o.title != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Link(
              destination: o.anchor!,
              child: pw.Row(children: [
                pw.Text(o.title!),
                pw.SizedBox(width: 6),
                pw.Expanded(child: pw.Divider(borderStyle: pw.BorderStyle.dotted, thickness: 0.6, color: PdfColors.grey600)),
                pw.SizedBox(width: 6),
                pw.DelayedWidget(build: (_) => pw.Text('${(int.tryParse(o.page ?? '') ?? 0) - offset}')),
              ]),
            ),
          ),
    ]);
  }
}
