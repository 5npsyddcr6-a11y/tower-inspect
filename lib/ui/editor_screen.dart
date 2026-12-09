import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/report.dart';
import '../services/storage.dart';
import 'checklist_section.dart';
import 'controller.dart';
import 'deficiency_section.dart';
import 'home_screen.dart';
import 'import_screen.dart';
import 'info_section.dart';
import 'measurements_section.dart';
import 'photos_section.dart';
import 'review_section.dart';

class _Section {
  final String label;
  final IconData icon;
  final Widget Function(ReportController) build;
  const _Section(this.label, this.icon, this.build);
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.storage, required this.report});
  final Storage storage;
  final Report report;
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final ReportController ctl = ReportController(widget.storage, widget.report);
  int index = 0;

  List<_Section> get sections => [
        _Section('Site & inspection', Icons.place, (c) => InfoSection(ctl: c)),
        _Section('Checklist', Icons.checklist, (c) => ChecklistSection(ctl: c)),
        _Section('Deficiencies', Icons.report_problem, (c) => DeficiencySection(ctl: c)),
        _Section('Site photos', Icons.photo_library, (c) => PhotosSection(ctl: c)),
        if (ctl.report.type.hasMeasurements)
          _Section('Measurements', Icons.straighten, (c) => MeasurementsSection(ctl: c)),
        _Section('Review & PDF', Icons.picture_as_pdf, (c) => ReviewSection(ctl: c)),
      ];

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final f = await ctl.storage.export(ctl.report);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/zip')],
      subject: ctl.report.title,
      text: 'Inspection report ${ctl.report.title}',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = sections;
    if (index >= s.length) index = 0;
    return ListenableBuilder(
      listenable: ctl,
      builder: (context, _) {
        final r = ctl.report;
        return LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 760;
          final body = KeyedSubtree(key: ValueKey(index), child: s[index].build(ctl));
          return Scaffold(
            appBar: AppBar(
              title: Row(children: [
                Icon(towerIcon(r.type)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('${r.title.isEmpty ? 'New report' : r.title} · ${r.type.label}',
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
              actions: [
                PopupMenuButton<bool>(
                  tooltip: 'Fill from a document',
                  icon: const Icon(Icons.document_scanner),
                  onSelected: (ai) => importFromFile(context, ctl, forceAi: ai),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: false,
                      child: ListTile(
                        leading: Icon(Icons.description),
                        title: Text('Fill from a PDF or photo'),
                        subtitle: Text('Last year\'s report is read offline'),
                      ),
                    ),
                    PopupMenuItem(
                      value: true,
                      child: ListTile(
                        leading: Icon(Icons.auto_awesome),
                        title: Text('Read with Claude AI'),
                        subtitle: Text('Drawings, profiles, scans, ID tags'),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  tooltip: 'Send to OneDrive / share',
                  icon: const Icon(Icons.cloud_upload),
                  onPressed: _share,
                ),
                const SizedBox(width: 8),
              ],
            ),
            drawer: wide
                ? null
                : Drawer(
                    child: ListView(children: [
                      for (var i = 0; i < s.length; i++)
                        ListTile(
                          leading: Icon(s[i].icon),
                          title: Text(s[i].label),
                          selected: i == index,
                          onTap: () {
                            Navigator.pop(context);
                            setState(() => index = i);
                          },
                        ),
                    ]),
                  ),
            body: wide
                ? Row(children: [
                    NavigationRail(
                      selectedIndex: index,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (i) => setState(() => index = i),
                      destinations: [
                        for (final x in s) NavigationRailDestination(icon: Icon(x.icon), label: Text(x.label)),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ])
                : body,
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: index,
                    onDestinationSelected: (i) => setState(() => index = i),
                    destinations: [for (final x in s) NavigationDestination(icon: Icon(x.icon), label: x.label)],
                  ),
          );
        });
      },
    );
  }
}
