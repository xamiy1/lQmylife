import 'dart:math';

final Random _rng = Random();

String uid() {
  final time = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final rand = _rng.nextInt(1 << 30).toRadixString(36).padLeft(6, '0');
  return time + rand.substring(0, 5);
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Same format as the web app's todayKey(): YYYY-MM-DD in local time.
String todayKey([DateTime? date]) {
  final d = date ?? DateTime.now();
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

/// Case-insensitive search over the given fields (same as the web filterList).
List<Map<String, dynamic>> filterList(
    List<Map<String, dynamic>> items, String query, List<String> fields) {
  if (query.isEmpty) return items;
  final q = query.toLowerCase();
  return items.where((item) {
    return fields.any((f) => (item[f] ?? '').toString().toLowerCase().contains(q));
  }).toList();
}

/// Same wording as the web formatTaskDuration().
String formatDuration(int ms, bool ar) {
  var mins = max(0, ms) ~/ 60000;
  final days = mins ~/ 1440;
  mins %= 1440;
  final hours = mins ~/ 60;
  mins %= 60;
  final parts = <String>[];
  if (ar) {
    if (days > 0) parts.add(days == 1 ? 'يوم' : days == 2 ? 'يومان' : '$days أيام');
    if (hours > 0) parts.add(hours == 1 ? 'ساعة' : hours == 2 ? 'ساعتان' : '$hours ساعات');
    if (mins > 0 || parts.isEmpty) parts.add('$mins دقيقة');
    return parts.join(' و');
  }
  if (days > 0) parts.add('$days day${days == 1 ? '' : 's'}');
  if (hours > 0) parts.add('$hours hour${hours == 1 ? '' : 's'}');
  if (mins > 0 || parts.isEmpty) parts.add('$mins minute${mins == 1 ? '' : 's'}');
  return parts.join(' ');
}

/// Web preferences.dateFormat: 'auto', 'dmy', 'mdy' or 'ymd'. AppState keeps it in sync with the db.
String dateFormatPref = 'auto';

/// Date and time. 'auto' and 'dmy' give DD/MM/YYYY (the Dart app's existing output);
/// 'mdy' gives MM/DD/YYYY and 'ymd' gives YYYY-MM-DD, as in the web settings.
String formatDateTime(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${formatDateOnly(d)} ${_two(d.hour)}:${_two(d.minute)}';
}

/// Date only, in the preference format (web arDate with preferences.dateFormat).
String formatDateOnly(DateTime d) {
  final dd = _two(d.day);
  final mm = _two(d.month);
  final yyyy = '${d.year}';
  return switch (dateFormatPref) {
    'mdy' => '$mm/$dd/$yyyy',
    'ymd' => '$yyyy-$mm-$dd',
    _ => '$dd/$mm/$yyyy',
  };
}

/// Month and day only, in the preference format (for chart and table labels).
String formatShortDate(DateTime d) {
  final dd = _two(d.day);
  final mm = _two(d.month);
  return switch (dateFormatPref) {
    'mdy' => '$mm/$dd',
    'ymd' => '$mm-$dd',
    _ => '$dd/$mm',
  };
}
