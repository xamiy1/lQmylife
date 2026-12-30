// Data model mirrors the web app's DB object (same keys, same shapes), so the
// same Firestore document works for both the website and this app.
// Unknown keys coming from the cloud are kept as-is and never dropped.

Map<String, dynamic> defaultDb() {
  return <String, dynamic>{
    'tasks': <dynamic>[],
    'habits': <dynamic>[],
    'notes': <dynamic>[],
    'goals': <dynamic>[],
    'water': <String, dynamic>{},
    'waterGoal': 8,
    'sleep': <String, dynamic>{},
    'exercises': <dynamic>[],
    'weights': <dynamic>[],
    'dark': false,
    'fitlife': <String, dynamic>{'plans': <dynamic>[], 'todayDone': <String, dynamic>{}},
    'study': <String, dynamic>{'tasks': <dynamic>[]},
    'html': <String, dynamic>{
      'projects': <dynamic>[],
      'currentCode': <String, dynamic>{
        'html': '<h1>Hello!</h1>',
        'css': 'body{font-family:sans-serif;padding:20px}',
        'js': '',
      },
      'currentName': 'Project',
    },
    'pdfs': <dynamic>[],
    'lifeAchievements': <dynamic>[],
    'levels': <String, dynamic>{},
    'profile': <String, dynamic>{},
    'auth': <String, dynamic>{
      'username': '',
      'isLoggedIn': false,
      'email': '',
      'uid': '',
    },
    'preferences': <String, dynamic>{'language': 'ar'},
  };
}

/// Fills in any missing top-level key without touching existing data.
Map<String, dynamic> normalizeDb(Map<String, dynamic> raw) {
  final defaults = defaultDb();
  defaults.forEach((key, value) {
    if (!raw.containsKey(key) || raw[key] == null) {
      raw[key] = value;
    }
  });
  return raw;
}

List<Map<String, dynamic>> listOf(Map<String, dynamic> db, String key) {
  final value = db[key];
  if (value is! List) return <Map<String, dynamic>>[];
  // Returns the stored maps themselves (not copies), so edits are saved.
  return value.whereType<Map<String, dynamic>>().toList();
}
