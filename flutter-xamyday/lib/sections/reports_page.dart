import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'health_page.dart' show tr;

/// Reports (web routes.reports). Periods: 7 days, 30 days, all.
/// Differences from the web app:
///  - water is shown in ml (the Dart water page stores ml, not cups);
///  - usage time and the quality profile are not ported (they are browser-local in the web app);
///  - the custom date range is not ported yet.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.app});
  final AppState app;
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

DateTime? _parseKey(String k) => DateTime.tryParse('${k}T12:00:00');

String _keyOf(DateTime d) => todayKey(d);

String _dayLabel(DateTime d) {
  const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const ar = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  return (I18n.ar ? ar : en)[d.weekday - 1];
}

String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class _Day {
  _Day(this.key, this.label, this.shortDate);
  final String key;
  final String label;
  final String shortDate;
  int tasksDone = 0;
  int habitsDone = 0;
  int water = 0;
  double sleep = 0;
  int exerciseMin = 0;
}

class _Totals {
  int tasks = 0;
  int habits = 0;
  int water = 0;
  double sleepAvg = 0;
  int exercise = 0;
}

class _ReportsPageState extends State<ReportsPage> {
  String _period = '7';

  @override
  Widget build(BuildContext context) {
    final db = widget.app.db;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final waterDaily = (db['waterDaily'] as Map?) ?? const {};
    final sleepMap = (db['sleep'] as Map?) ?? const {};
    final tasks = listOf(db, 'tasks');
    final habits = listOf(db, 'habits');
    final exercises = listOf(db, 'exercises');

    String? taskDay(Map<String, dynamic> t) {
      final c = ((t['completedAt'] ?? 0) as num).toInt();
      return c > 0 ? _keyOf(DateTime.fromMillisecondsSinceEpoch(c)) : null;
    }

    // Earliest date with any recorded activity (used by the "all" period).
    final allKeys = <String>[
      ...waterDaily.keys.map((k) => k.toString()),
      ...sleepMap.keys.map((k) => k.toString()),
      ...exercises.map((e) => (e['date'] ?? '').toString()),
      for (final t in tasks) if (taskDay(t) != null) taskDay(t)!,
      for (final h in habits) if (h['lastDone'] != null) h['lastDone'].toString(),
    ].where((k) => _parseKey(k) != null).toList()
      ..sort();

    final DateTime start;
    if (_period == 'all') {
      start = allKeys.isEmpty ? today : DateTime.parse(allKeys.first);
    } else {
      final count = int.tryParse(_period) ?? 7;
      start = DateTime(today.year, today.month, today.day - (count - 1));
    }
    final end = today;
    final startDay = DateTime(start.year, start.month, start.day);
    final dayCount = DateTime.utc(end.year, end.month, end.day)
            .difference(DateTime.utc(startDay.year, startDay.month, startDay.day))
            .inDays +
        1;

    final days = <_Day>[];
    for (var i = 0; i < dayCount; i++) {
      final d = DateTime(startDay.year, startDay.month, startDay.day + i);
      days.add(_Day(_keyOf(d), _dayLabel(d), '${d.day}/${d.month}'));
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

    _Totals sumOf(Iterable<_Day> ds) {
      final t = _Totals();
      final sleeping = <double>[];
      for (final d in ds) {
        t.tasks += d.tasksDone;
        t.habits += d.habitsDone;
        t.water += d.water;
        t.exercise += d.exerciseMin;
        if (d.sleep > 0) sleeping.add(d.sleep);
      }
      t.sleepAvg = sleeping.isEmpty ? 0 : sleeping.reduce((a, b) => a + b) / sleeping.length;
      return t;
    }

    final cur = sumOf(days);

    // Previous period of the same length (web: previousStart .. previousEnd).
    final prevStartKey = _keyOf(DateTime(startDay.year, startDay.month, startDay.day - dayCount));
    final prevEndKey = _keyOf(DateTime(startDay.year, startDay.month, startDay.day - 1));
    bool inPrev(String k) => k.compareTo(prevStartKey) >= 0 && k.compareTo(prevEndKey) <= 0;
    var prevWater = 0;
    for (final e in waterDaily.entries) {
      final rec = e.value;
      if (inPrev(e.key.toString()) && rec is Map) prevWater += (rec['intakeMl'] as num? ?? 0).toInt();
    }
    final prevSleep = sleepMap.entries.where((e) => inPrev(e.key.toString()) && ((e.value ?? 0) as num) > 0).map((e) => ((e.value ?? 0) as num).toDouble()).toList();
    final prev = _Totals()
      ..tasks = tasks.where((t) => taskDay(t) != null && inPrev(taskDay(t)!)).length
      ..habits = habits.where((h) => h['lastDone'] != null && inPrev(h['lastDone'].toString())).length
      ..water = prevWater
      ..sleepAvg = prevSleep.isEmpty ? 0 : prevSleep.reduce((a, b) => a + b) / prevSleep.length
      ..exercise = exercises.where((e) => inPrev((e['date'] ?? '').toString())).fold<int>(0, (a, e) => a + ((e['minutes'] ?? 0) as num).toInt());

    final relevantTasks = tasks.where((t) {
      final c = ((t['created'] ?? 0) as num).toInt();
      final done = taskDay(t);
      final createdIn = c > 0 && _keyOf(DateTime.fromMillisecondsSinceEpoch(c)).compareTo(startKey) >= 0 && _keyOf(DateTime.fromMillisecondsSinceEpoch(c)).compareTo(endKey) <= 0;
      final doneIn = done != null && done.compareTo(startKey) >= 0 && done.compareTo(endKey) <= 0;
      return createdIn || doneIn;
    }).length;
    final completionRate = relevantTasks == 0 ? 0 : (cur.tasks / relevantTasks * 100).round().clamp(0, 100);

    final chartDays = days.length > 31
        ? [for (var i = 0; i < days.length; i++) if (i % (days.length / 31).ceil() == 0 || i == days.length - 1) days[i]]
        : days;
    final chartMax = chartDays.fold<int>(1, (m, d) => (d.tasksDone + d.habitsDone) > m ? d.tasksDone + d.habitsDone : m);
    final showCompare = _period != 'all';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('التقارير', 'Reports'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: '7', label: Text(tr('7 أيام', '7 days'))),
            ButtonSegment(value: '30', label: Text(tr('30 يوماً', '30 days'))),
            ButtonSegment(value: 'all', label: Text(tr('الكل', 'All'))),
          ],
          selected: {_period},
          onSelectionChanged: (v) => setState(() => _period = v.first),
        ),
        const SizedBox(height: 6),
        Text('${_fmtDate(startDay)} – ${_fmtDate(end)}', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        _statRow([
          _stat(tr('المهام المنجزة', 'Tasks done'), '${cur.tasks}', showCompare ? _cmp(cur.tasks.toDouble(), prev.tasks.toDouble(), 0) : null),
          _stat(tr('العادات المنجزة', 'Habits done'), '${cur.habits}', showCompare ? _cmp(cur.habits.toDouble(), prev.habits.toDouble(), 0) : null),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('الماء (ml)', 'Water (ml)'), '${cur.water}', showCompare ? _cmp(cur.water.toDouble(), prev.water.toDouble(), 0) : null),
          _stat(tr('متوسط النوم', 'Sleep average'), '${cur.sleepAvg.toStringAsFixed(1)} h', showCompare ? _cmp(cur.sleepAvg, prev.sleepAvg, 1, unit: 'h') : null),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('دقائق التمارين', 'Exercise minutes'), '${cur.exercise}', showCompare ? _cmp(cur.exercise.toDouble(), prev.exercise.toDouble(), 0) : null),
          _stat(tr('نسبة إنجاز المهام', 'Task completion'), '$completionRate%', null),
        ]),
        const SizedBox(height: 16),
        Text(tr('النشاط خلال الفترة', 'Activity in this period'), style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in chartDays)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        height: ((d.tasksDone + d.habitsDone) / chartMax * 110).clamp(0, 110).toDouble(),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(height: 4),
                      Text(d.shortDate, style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${tr('المهام', 'Tasks')} + ${tr('العادات', 'Habits')}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Text(
          tr('يشمل الماء بالمللي لأن تطبيق Dart يخزنه بالمللي. وقت الاستخدام غير متوفر في هذه النسخة.',
              'Water is in ml because the Dart app stores ml. Usage time is not available in this version.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  String _cmp(double current, double previous, int decimals, {String unit = ''}) {
    final diff = current - previous;
    final sign = diff > 0 ? '+' : '';
    final dStr = diff == 0 ? '0' : '$sign${diff.toStringAsFixed(decimals)}$unit';
    return '${tr('السابق', 'Previous')}: ${previous.toStringAsFixed(decimals)}$unit · ${tr('التغير', 'Change')}: $dStr';
  }

  Widget _statRow(List<Widget> children) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(const SizedBox(width: 10));
      out.add(Expanded(child: children[i]));
    }
    return Row(children: out);
  }

  Widget _stat(String label, String value, String? compare) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          if (compare != null) Text(compare, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}
