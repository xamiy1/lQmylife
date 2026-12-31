// Report calculations, ported from the web's routes.reports (life-app/index.html 2650).
// Shared by the Reports screen and the PDF export so both show the same numbers.
import 'db.dart';
import 'util.dart';

class ReportDay {
  ReportDay(this.key, this.label, this.shortDate);
  final String key;
  final String label;
  final String shortDate;
  int tasksDone = 0;
  int habitsDone = 0;
  int water = 0; // ml, from db['waterDaily'] (the Dart water page writes ml)
  double sleep = 0;
  int exerciseMin = 0;
  int usageSeconds = 0;
}

class ReportTotals {
  int tasks = 0;
  int habits = 0;
  int water = 0;
  double sleepAvg = 0;
  int sleepDays = 0;
  int exercise = 0;
  int usage = 0;
}

class ReportData {
  ReportData({
    required this.period,
    required this.start,
    required this.end,
    required this.days,
    required this.cur,
    required this.prev,
    required this.completionRate,
    required this.totalTasks,
    required this.totalHabits,
    required this.legacyTasks,
    required this.lastWeightKg,
    required this.sampledDays,
  });

  /// '7', '30', '90', 'all' or 'custom'.
  final String period;
  final DateTime start;
  final DateTime end;
  final List<ReportDay> days;
  final ReportTotals cur;
  final ReportTotals prev;
  final int completionRate;
  final int totalTasks;
  final int totalHabits;
  final int legacyTasks;
  final double? lastWeightKg;
  /// True when the period has more than 90 days, so the daily table is sampled.
  final bool sampledDays;

  bool get showCompare => period != 'all';
}

DateTime? _parseKey(String k) => DateTime.tryParse('${k}T12:00:00');

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Web routes.reports period logic. [customStart]/[customEnd] are used only for 'custom'.
ReportData buildReport(
  Map<String, dynamic> db, {
  required String period,
  DateTime? customStart,
  DateTime? customEnd,
  DateTime? now,
  required bool ar,
}) {
  final today = _dayOnly(now ?? DateTime.now());
  final waterDaily = (db['waterDaily'] as Map?) ?? const {};
  final sleepMap = (db['sleep'] as Map?) ?? const {};
  final tasks = listOf(db, 'tasks');
  final habits = listOf(db, 'habits');
  final exercises = listOf(db, 'exercises');
  final usageMap = (db['usageDaily'] as Map?) ?? const {};

  String? taskDay(Map<String, dynamic> t) {
    final c = ((t['completedAt'] ?? 0) as num).toInt();
    return c > 0 ? todayKey(DateTime.fromMillisecondsSinceEpoch(c)) : null;
  }

  // Earliest date with any recorded activity (used by 'all').
  final allKeys = <String>[
    ...waterDaily.keys.map((k) => k.toString()),
    ...sleepMap.keys.map((k) => k.toString()),
    ...exercises.map((e) => (e['date'] ?? '').toString()),
    for (final t in tasks)
      if (taskDay(t) != null) taskDay(t)!,
    for (final h in habits)
      if (h['lastDone'] != null) h['lastDone'].toString(),
  ].where((k) => _parseKey(k) != null).toList()
    ..sort();

  DateTime start;
  DateTime end = today;
  if (period == 'all') {
    start = allKeys.isEmpty ? today : _dayOnly(_parseKey(allKeys.first)!);
  } else if (period == 'custom') {
    start = _dayOnly(customStart ?? DateTime(today.year, today.month, today.day - 6));
    end = _dayOnly(customEnd ?? today);
    if (start.isAfter(end)) {
      final tmp = start;
      start = end;
      end = tmp;
    }
  } else {
    final count = int.tryParse(period) ?? 7;
    start = DateTime(today.year, today.month, today.day - (count - 1));
  }
  final startDay = _dayOnly(start);
  final endDay = _dayOnly(end);
  final dayCount = DateTime.utc(endDay.year, endDay.month, endDay.day)
          .difference(DateTime.utc(startDay.year, startDay.month, startDay.day))
          .inDays +
      1;

  final days = <ReportDay>[];
  for (var i = 0; i < dayCount; i++) {
    final d = DateTime(startDay.year, startDay.month, startDay.day + i);
    days.add(ReportDay(todayKey(d), _dayLabelOf(d, ar), '${d.day}/${d.month}'));
  }
  final byKey = {for (final d in days) d.key: d};
  final startKey = days.first.key;
  final endKey = days.last.key;

  for (final e in waterDaily.entries) {
    final d = byKey[e.key.toString()];
    final rec = e.value;
    if (d != null && rec is Map) d.water = (rec['intakeMl'] as num? ?? 0).toInt();
  }
  for (final e in sleepMap.entries) {
    final d = byKey[e.key.toString()];
    if (d != null) d.sleep = ((e.value ?? 0) as num).toDouble();
  }
  for (final e in usageMap.entries) {
    final d = byKey[e.key.toString()];
    if (d != null) d.usageSeconds = ((e.value ?? 0) as num).toInt();
  }
  for (final t in tasks) {
    final k = taskDay(t);
    if (k != null) byKey[k]?.tasksDone++;
  }
  for (final h in habits) {
    final k = h['lastDone']?.toString();
    if (k != null) byKey[k]?.habitsDone++;
  }
  for (final e in exercises) {
    final d = byKey[(e['date'] ?? '').toString()];
    if (d != null) d.exerciseMin += ((e['minutes'] ?? 0) as num).toInt().clamp(0, 100000);
  }

  ReportTotals sumOf(Iterable<ReportDay> ds) {
    final t = ReportTotals();
    final sleeping = <double>[];
    for (final d in ds) {
      t.tasks += d.tasksDone;
      t.habits += d.habitsDone;
      t.water += d.water;
      t.exercise += d.exerciseMin;
      t.usage += d.usageSeconds;
      if (d.sleep > 0) sleeping.add(d.sleep);
    }
    t.sleepDays = sleeping.length;
    t.sleepAvg = sleeping.isEmpty ? 0 : sleeping.reduce((a, b) => a + b) / sleeping.length;
    return t;
  }

  final cur = sumOf(days);

  // Previous period of the same length (web: previousStart .. previousEnd).
  final prevStartKey = todayKey(DateTime(startDay.year, startDay.month, startDay.day - dayCount));
  final prevEndKey = todayKey(DateTime(startDay.year, startDay.month, startDay.day - 1));
  bool inPrev(String k) => k.compareTo(prevStartKey) >= 0 && k.compareTo(prevEndKey) <= 0;
  var prevWater = 0;
  for (final e in waterDaily.entries) {
    final rec = e.value;
    if (inPrev(e.key.toString()) && rec is Map) prevWater += (rec['intakeMl'] as num? ?? 0).toInt();
  }
  final prevSleep = sleepMap.entries
      .where((e) => inPrev(e.key.toString()) && ((e.value ?? 0) as num) > 0)
      .map((e) => ((e.value ?? 0) as num).toDouble())
      .toList();
  var prevUsage = 0;
  for (final e in usageMap.entries) {
    if (inPrev(e.key.toString())) prevUsage += ((e.value ?? 0) as num).toInt();
  }
  final prev = ReportTotals()
    ..tasks = tasks.where((t) => taskDay(t) != null && inPrev(taskDay(t)!)).length
    ..habits = habits.where((h) => h['lastDone'] != null && inPrev(h['lastDone'].toString())).length
    ..water = prevWater
    ..sleepDays = prevSleep.length
    ..sleepAvg = prevSleep.isEmpty ? 0 : prevSleep.reduce((a, b) => a + b) / prevSleep.length
    ..exercise = exercises
        .where((e) => inPrev((e['date'] ?? '').toString()))
        .fold<int>(0, (a, e) => a + ((e['minutes'] ?? 0) as num).toInt())
    ..usage = prevUsage;

  final relevantTasks = tasks.where((t) {
    final c = ((t['created'] ?? 0) as num).toInt();
    final done = taskDay(t);
    final createdIn = c > 0 &&
        todayKey(DateTime.fromMillisecondsSinceEpoch(c)).compareTo(startKey) >= 0 &&
        todayKey(DateTime.fromMillisecondsSinceEpoch(c)).compareTo(endKey) <= 0;
    final doneIn = done != null && done.compareTo(startKey) >= 0 && done.compareTo(endKey) <= 0;
    return createdIn || doneIn;
  }).length;
  final completionRate =
      relevantTasks == 0 ? 0 : (cur.tasks / relevantTasks * 100).round().clamp(0, 100);

  // Done tasks without a completion timestamp (web legacyTaskCount).
  final legacyTasks = tasks.where((t) => t['done'] == true && ((t['completedAt'] ?? 0) as num) <= 0).length;

  final weights = listOf(db, 'weights');

  return ReportData(
    period: period,
    start: startDay,
    end: endDay,
    days: days,
    cur: cur,
    prev: prev,
    completionRate: completionRate,
    totalTasks: tasks.length,
    totalHabits: habits.length,
    legacyTasks: legacyTasks,
    lastWeightKg: weights.isEmpty ? null : ((weights.first['kg'] ?? 0) as num).toDouble(),
    sampledDays: days.length > 90,
  );
}

const _enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _arDays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

String _dayLabelOf(DateTime d, bool ar) => ar ? _arDays[d.weekday - 1] : _enDays[d.weekday - 1];

/// Daily rows and the activity chart are sampled the same way as the web.
List<T> sampleEvery<T>(List<T> items, int limit) {
  if (items.length <= limit) return items;
  final step = (items.length / limit).ceil();
  return [for (var i = 0; i < items.length; i++) if (i % step == 0 || i == items.length - 1) items[i]];
}

/// Web durationLabel(sec): "h س m د s ث" in Arabic, "h m s" in English.
String durationLabel(int sec, bool ar) {
  sec = sec < 0 ? 0 : sec;
  final h = sec ~/ 3600;
  final m = (sec % 3600) ~/ 60;
  final s = sec % 60;
  return ar ? '$h س $m د $s ث' : '${h}h ${m}m ${s}s';
}
