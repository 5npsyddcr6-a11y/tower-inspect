import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

/// Returns the text of every page of a PDF, pages separated by a blank line.
/// Scanned PDFs (images only) return little or no text.
Future<String> extractPdfText(Uint8List bytes) async {
  await pdfrxFlutterInitialize();
  final doc = await PdfDocument.openData(bytes, sourceName: 'import.pdf');
  try {
    final out = StringBuffer();
    for (final page in doc.pages) {
      final t = await page.loadText();
      if (t != null) {
        out.writeln(t.fullText);
        out.writeln();
      }
    }
    return out.toString();
  } finally {
    await doc.dispose();
  }
}
