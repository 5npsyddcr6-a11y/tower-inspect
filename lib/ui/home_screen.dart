import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/report.dart';
import '../models/tower_type.dart';
import '../services/settings.dart';
import '../services/storage.dart';
import 'editor_screen.dart';

IconData towerIcon(TowerType t) => switch (t) {
      TowerType.guyed => Icons.cell_tower,
      TowerType.selfSupport => Icons.change_history,
      TowerType.monopole => Icons.vertical_align_top,
      TowerType.rooftop => Icons.apartment,
    };

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Storage? storage;
  List<Report> reports = [];
  String filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    storage ??= await Storage.instance();
    final list = await storage!.list();
    if (mounted) setState(() => reports = list);
  }

  Future<void> _open(Report r) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(storage: storage!, report: r)));
    _load();
  }

  Future<void> _new() async {
    final type = await showDialog<TowerType>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New inspection report'),
        content: SizedBox(
          width: 520,
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (final t in TowerType.values)
              SizedBox(
                width: 250,
                height: 110,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(c, t),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(towerIcon(t), size: 40),
                    const SizedBox(height: 8),
                    Text(t.label, style: const TextStyle(fontSize: 18)),
                  ]),
                ),
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel'))],
      ),
    );
    if (type == null) return;
    final r = storage!.create(type);
    await storage!.save(r);
    await _open(r);
  }

  Future<void> _import() async {
    final f = await openFile(acceptedTypeGroups: [
      const XTypeGroup(label: 'Tower report', extensions: ['tower', 'zip'], uniformTypeIdentifiers: ['public.zip-archive']),
    ]);
    if (f == null) return;
    try {
      final r = await storage!.import(await f.readAsBytes());
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported ${r.title}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not import: $e')));
    }
  }

  Future<void> _settings() async {
    final st = await AppSettings.instance();
    if (!mounted) return;
    final c = TextEditingController(text: st.claudeApiKey);
    var hidden = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Settings'),
          content: SizedBox(
            width: 480,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Claude API key', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Used only by "Read with Claude AI" to read drawings and other documents. '
                  'Create a key at console.anthropic.com. Usage is billed to that account. The key stays on this device.'),
              const SizedBox(height: 10),
              TextField(
                controller: c,
                obscureText: hidden,
                decoration: InputDecoration(
                  hintText: 'sk-ant-…',
                  suffixIcon: IconButton(
                    icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => set(() => hidden = !hidden),
                  ),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) {
      st.claudeApiKey = c.text;
      await st.save();
    }
  }

  Future<void> _share(Report r) async {
    final f = await storage!.export(r);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/zip')],
      subject: r.title,
      text: 'Inspection report ${r.title}',
    ));
  }

  Future<void> _delete(Report r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this report?'),
        content: Text('${r.title.isEmpty ? 'Untitled' : r.title} and all its photos will be deleted from this device.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await storage!.delete(r);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report deleted')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete: $e')));
      }
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = reports
        .where((r) => filter.isEmpty || '${r.title} ${r.type.label}'.toLowerCase().contains(filter.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tower Inspect – CSA reports'),
        actions: [
          TextButton.icon(onPressed: _import, icon: const Icon(Icons.download), label: const Text('Open report file')),
          IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings), onPressed: _settings),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: storage == null ? null : _new,
        icon: const Icon(Icons.add),
        label: const Text('New report'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search site code or name'),
            onChanged: (s) => setState(() => filter = s),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? const Center(child: Text('No reports yet. Tap "New report" to start an inspection.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                  itemCount: shown.length,
                  itemBuilder: (c, i) {
                    final r = shown[i];
                    final done = r.checklist.values.where((a) => a.status != CheckStatus.none).length;
                    return Card(
                      child: ListTile(
                        leading: Icon(towerIcon(r.type), size: 36),
                        title: Text(r.title.isEmpty ? 'Untitled report' : r.title,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${r.type.label} · ${r.deficiencies.length} deficiencies · '
                            '$done checklist answers · edited ${DateFormat('yyyy-MM-dd HH:mm').format(r.updatedAt)}'),
                        onTap: () => _open(r),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Send to OneDrive / share',
                            icon: const Icon(Icons.cloud_upload_outlined),
                            onPressed: () => _share(r),
                          ),
                          IconButton(
                            tooltip: 'Delete report',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(r),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
