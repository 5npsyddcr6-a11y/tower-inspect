import 'package:material_ui/material_ui.dart';

import '../models/report.dart';
import '../services/storage.dart';
import 'controller.dart';
import 'info_section.dart';

/// Cover photo, the fixed site photo slots for the tower type, and the
/// Appendix 1 loading pages.
class PhotosSection extends StatelessWidget {
  const PhotosSection({super.key, required this.ctl});
  final ReportController ctl;

  String _sub(String s) => s
      .replaceAll('{leg1}', ctl.report.v('leg1').isEmpty ? '1' : ctl.report.v('leg1'))
      .replaceAll('{leg2}', ctl.report.v('leg2').isEmpty ? '2' : ctl.report.v('leg2'))
      .replaceAll('{leg3}', ctl.report.v('leg3').isEmpty ? '3' : ctl.report.v('leg3'));

  Future<void> _fill(BuildContext context, SitePhoto slot) async {
    final picked = await pickPhotos(context, multiple: false);
    if (picked.isEmpty) return;
    final old = slot.path;
    slot.path = await ctl.addPhotoBytes(picked.first);
    if (old != null) await ctl.deletePhotoFile(old);
    ctl.changed();
  }

  Future<void> _editSlot(BuildContext context, SitePhoto slot) async {
    var title = slot.title, sub = slot.subtitle;
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Photo caption'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            EditText(label: 'Title', value: title, onChanged: (v) => title = v),
            const SizedBox(height: 12),
            EditText(label: 'Second line', value: sub, onChanged: (v) => sub = v),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: const Text('Remove this slot')),
          if (slot.path != null) TextButton(onPressed: () => Navigator.pop(c, 'clear'), child: const Text('Remove photo')),
          FilledButton(onPressed: () => Navigator.pop(c, 'ok'), child: const Text('OK')),
        ],
      ),
    );
    if (res == 'ok') {
      slot.title = title;
      slot.subtitle = sub;
    } else if (res == 'clear' || res == 'delete') {
      if (slot.path != null) await ctl.deletePhotoFile(slot.path!);
      slot.path = null;
      if (res == 'delete') ctl.report.sitePhotos.remove(slot);
    }
    ctl.changed();
  }

  @override
  Widget build(BuildContext context) {
    final r = ctl.report;
    final filled = r.sitePhotos.where((p) => p.path != null).length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Cover photo', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Row(children: [
        _slotTile(
          context,
          path: r.coverPhoto,
          title: 'Cover',
          sub: 'Whole tower',
          onTap: () async {
            final picked = await pickPhotos(context, multiple: false);
            if (picked.isEmpty) return;
            final old = r.coverPhoto;
            r.coverPhoto = await ctl.addPhotoBytes(picked.first);
            if (old != null) await ctl.deletePhotoFile(old);
            ctl.changed();
          },
        ),
      ]),
      const SizedBox(height: 24),
      Row(children: [
        Text('Site photos ($filled of ${r.sitePhotos.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const Spacer(),
        TextButton.icon(
          onPressed: () {
            r.sitePhotos.add(SitePhoto(uid: uuid.v4(), title: 'Photo', subtitle: ''));
            ctl.changed();
          },
          icon: const Icon(Icons.add),
          label: const Text('Add a slot'),
        ),
      ]),
      const Text('Tap a frame to take or choose its photo. Long-press to change the caption. '
          'Empty frames are left out of the PDF.'),
      const SizedBox(height: 12),
      Wrap(spacing: 12, runSpacing: 12, children: [
        for (final s in r.sitePhotos)
          _slotTile(context,
              path: s.path,
              title: s.title,
              sub: _sub(s.subtitle),
              onTap: () => _fill(context, s),
              onLongPress: () => _editSlot(context, s)),
      ]),
      const SizedBox(height: 24),
      Row(children: [
        Text('Appendix 1 – ${r.type.loadingTitle}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const Spacer(),
        TextButton.icon(
          onPressed: () async {
            final picked = await pickPhotos(context);
            for (final b in picked) {
              r.loadingPages.add(await ctl.addPhotoBytes(b));
            }
            ctl.changed();
          },
          icon: const Icon(Icons.add),
          label: const Text('Add page images'),
        ),
      ]),
      const Text('Each image becomes one full page of Appendix 1 (for example the loading table exported as an image).'),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in r.loadingPages)
          PhotoThumb(ctl.photoFile(p), size: 120, onRemove: () async {
            r.loadingPages.remove(p);
            await ctl.deletePhotoFile(p);
            ctl.changed();
          }),
      ]),
      const SizedBox(height: 40),
    ]);
  }

  Widget _slotTile(BuildContext context,
      {String? path, required String title, required String sub, VoidCallback? onTap, VoidCallback? onLongPress}) {
    return SizedBox(
      width: 200,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          child: Column(children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: path == null
                  ? Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.add_a_photo, size: 36, color: Colors.grey),
                    )
                  : Image.file(ctl.photoFile(path), fit: BoxFit.cover, cacheWidth: 400, gaplessPlayback: true),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Column(children: [
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
