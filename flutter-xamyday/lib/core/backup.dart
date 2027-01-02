// Backup and restore, same file format as the web app (mylife-backup, schemaVersion 1).
// Only the keys listed in the web's BACKUP_ALLOWED_KEYS are exported or restored.
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'db.dart';

const String backupFormat = 'mylife-backup';
const int backupSchemaVersion = 1;
const int backupMaxBytes = 25 * 1024 * 1024;

const List<String> backupAllowedKeys = [
  'tasks', 'habits', 'notes', 'water', 'waterGoal', 'sleep', 'exercises', 'weights', 'dark', 'themeMode',
  'fitlife', 'study', 'html', 'pdfs', 'goals', 'lifeAchievements', 'levels', 'auth',
  'preferences', 'achievements', 'profile', 'waterDaily', 'waterGoalLockedAt', 'waterGoalMl',
];

class BackupException implements Exception {
  BackupException(this.message);
  final String message;
}

Map<String, dynamic> buildBackup(AppState app) {
  final data = <String, dynamic>{};
  for (final k in backupAllowedKeys) {
    if (app.db.containsKey(k)) data[k] = app.db[k];
  }
  return {
    'format': backupFormat,
    'schemaVersion': backupSchemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'data': data,
  };
}

/// Writes the backup into the app's external files folder (or documents folder if unavailable).
/// Returns the full path of the saved file.
Future<String> exportBackup(AppState app) async {
  final dir = (await getExternalStorageDirectory()) ?? (await getApplicationDocumentsDirectory());
  final stamp = DateTime.now().toIso8601String().substring(0, 10);
  final path = '${dir.path}/mylife-backup-$stamp.json';
  final text = const JsonEncoder.withIndent('  ').convert(buildBackup(app));
  await File(path).writeAsString(text, flush: true);
  return path;
}

/// Opens a backup file chosen by the user, validates it and returns its data map.
/// Returns null when the user cancels.
Future<Map<String, dynamic>?> pickBackup() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(label: 'JSON', extensions: ['json'], mimeTypes: ['application/json']),
    ],
  );
  if (file == null) return null;
  if (await file.length() > backupMaxBytes) {
    throw BackupException('size');
  }
  Object? parsed;
  try {
    parsed = jsonDecode(await file.readAsString());
  } catch (_) {
    throw BackupException('invalid');
  }
  if (parsed is! Map || parsed['format'] != backupFormat) throw BackupException('invalid');
  final schema = parsed['schemaVersion'];
  if (schema is! int || schema < 1 || schema > backupSchemaVersion) throw BackupException('schema');
  final data = parsed['data'];
  if (data is! Map) throw BackupException('invalid');
  return data.map((k, v) => MapEntry(k.toString(), v));
}

/// Applies a validated backup. Keeps the current sign-in (auth) so restoring never signs the user out.
/// The current data is written to a pre-restore file first.
Future<void> restoreBackup(AppState app, Map<String, dynamic> data) async {
  final dir = await getApplicationDocumentsDirectory();
  await File('${dir.path}/mylife-pre-restore.json')
      .writeAsString(jsonEncode(buildBackup(app)), flush: true);
  final currentAuth = app.db['auth'];
  for (final k in backupAllowedKeys) {
    if (k == 'auth') continue;
    if (data.containsKey(k)) app.db[k] = data[k];
  }
  app.db['auth'] = currentAuth;
  app.db = normalizeDb(app.db);
  app.save();
}
