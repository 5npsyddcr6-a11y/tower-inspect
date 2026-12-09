import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/report.dart';
import '../services/pdf_report.dart';
import '../services/storage.dart';

bool get isDesktop => Platform.isWindows || Platform.isLinux || Platform.isMacOS;

/// Holds the open report and saves it shortly after every change.
class ReportController extends ChangeNotifier {
  ReportController(this.storage, this.report);
  final Storage storage;
  final Report report;
  Timer? _saveTimer;
  bool saving = false;

  void changed({bool rebuild = true}) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), save);
    if (rebuild) notifyListeners();
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    saving = true;
    await storage.save(report);
    saving = false;
  }

  File photoFile(String rel) => storage.fileOf(report, rel);

  Future<String> addPhotoBytes(Uint8List bytes) => storage.addPhoto(report, bytes);

  Future<void> deletePhotoFile(String rel) async {
    final f = photoFile(rel);
    if (await f.exists()) await f.delete();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    storage.save(report);
    super.dispose();
  }
}

/// Asks for one or more photos: camera or gallery on the tablet, a file
/// picker on the PC. Returns the bytes of each picked photo.
Future<List<Uint8List>> pickPhotos(BuildContext context, {bool multiple = true}) async {
  if (isDesktop) {
    const group = XTypeGroup(label: 'Photos', extensions: ['jpg', 'jpeg', 'png', 'heic']);
    final files = multiple
        ? await openFiles(acceptedTypeGroups: [group])
        : [?await openFile(acceptedTypeGroups: [group])];
    return [for (final f in files) await f.readAsBytes()];
  }
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.photo_camera, size: 32),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(c, ImageSource.camera),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library, size: 32),
          title: Text(multiple ? 'Choose from gallery (several allowed)' : 'Choose from gallery'),
          onTap: () => Navigator.pop(c, ImageSource.gallery),
        ),
      ]),
    ),
  );
  if (source == null) return [];
  final picker = ImagePicker();
  if (source == ImageSource.gallery && multiple) {
    final files = await picker.pickMultiImage();
    return [for (final f in files) await f.readAsBytes()];
  }
  final f = await picker.pickImage(source: source);
  return f == null ? [] : [await f.readAsBytes()];
}

Future<PdfAssets> loadPdfAssets() async {
  Future<Uint8List> a(String p) async => (await rootBundle.load(p)).buffer.asUint8List();
  return PdfAssets(
    regular: await a('assets/fonts/Carlito-Regular.ttf'),
    bold: await a('assets/fonts/Carlito-Bold.ttf'),
    italic: await a('assets/fonts/Carlito-Italic.ttf'),
    clientLogo: await a('assets/logos/terrion.jpg'),
    medesaLogo: await a('assets/logos/medesa.jpg'),
    groupLogo: await a('assets/logos/madysta.jpg'),
  );
}

/// Small thumbnail of a photo stored in the report.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.file, {super.key, this.size = 96, this.onTap, this.onRemove});
  final File file;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      InkWell(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.file(file,
              width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 2).round(), gaplessPlayback: true,
              errorBuilder: (_, _, _) => Container(width: size, height: size, color: Colors.grey.shade300)),
        ),
      ),
      if (onRemove != null)
        Positioned(
          right: 0,
          top: 0,
          child: Material(
            color: Colors.black54,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onRemove,
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 16, color: Colors.white)),
            ),
          ),
        ),
    ]);
  }
}

Color priorityColor(Priority p) => switch (p) {
      Priority.s => const Color(0xFFB71C1C),
      Priority.a => const Color(0xFFE53935),
      Priority.b => const Color(0xFFFB8C00),
      Priority.c => const Color(0xFFFBC02D),
      Priority.d => const Color(0xFF1E88E5),
      Priority.r => const Color(0xFF43A047),
    };
