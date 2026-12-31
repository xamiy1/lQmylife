// PDF file bytes live in the app documents folder, one file per library id.
// The web app keeps them in IndexedDB (life_organizer_pdfs_v1); only metadata goes in the DB.
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class PdfStore {
  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/pdfs');
    if (!await d.exists()) {
      await d.create(recursive: true);
    }
    return d;
  }

  static Future<void> save(String id, Uint8List bytes) async {
    final d = await _dir();
    await File('${d.path}/$id.pdf').writeAsBytes(bytes, flush: true);
  }

  static Future<Uint8List?> read(String id) async {
    final d = await _dir();
    final f = File('${d.path}/$id.pdf');
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  static Future<void> delete(String id) async {
    final d = await _dir();
    final f = File('${d.path}/$id.pdf');
    if (await f.exists()) {
      await f.delete();
    }
  }
}
