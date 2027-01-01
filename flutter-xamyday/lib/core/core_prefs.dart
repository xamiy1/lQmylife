// Small shared helper: the preferences map of the database, created when missing.
Map<String, dynamic> prefsOf(Map<String, dynamic> db) {
  if (db['preferences'] is! Map) db['preferences'] = <String, dynamic>{};
  return (db['preferences'] as Map).cast<String, dynamic>();
}
