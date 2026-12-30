import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'db.dart';

/// Local storage (replaces the browser localStorage). The app's files
/// directory is requested from native code through a built-in MethodChannel,
/// so no external plugin is needed.
class Store {
  static const MethodChannel _platform = MethodChannel('xamyday/platform');
  static String? _dir;

  static Future<String> _directory() async {
    if (_dir != null) return _dir!;
    String dir;
    try {
      dir = await _platform.invokeMethod<String>('filesDir') ?? Directory.systemTemp.path;
    } on MissingPluginException {
      dir = Directory.systemTemp.path;
    }
    _dir = dir;
    return dir;
  }

  static Future<Map<String, dynamic>?> readDb() async {
    final file = File('${await _directory()}/xamyday_db.json');
    if (!await file.exists()) return null;
    final decoded = jsonDecode(await file.readAsString());
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  static Future<void> writeDb(Map<String, dynamic> db) async {
    final file = File('${await _directory()}/xamyday_db.json');
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(db), flush: true);
    await tmp.rename(file.path);
  }

  /// Session tokens are kept apart from the synced data.
  static Future<Map<String, dynamic>?> readSession() async {
    final file = File('${await _directory()}/xamyday_session.json');
    if (!await file.exists()) return null;
    final decoded = jsonDecode(await file.readAsString());
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  static Future<void> writeSession(Map<String, dynamic>? session) async {
    final file = File('${await _directory()}/xamyday_session.json');
    if (session == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.writeAsString(jsonEncode(session), flush: true);
  }
}
