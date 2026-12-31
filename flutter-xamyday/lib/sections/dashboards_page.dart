import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/util.dart';
import 'health_page.dart' show tr, healthDayKey;
import 'study_page.dart' show studyOf;

/// Health summary (web routes['health-dashboard']).
/// Not ported yet: the web app's FitLife plan progress and the life achievements count.
class HealthDashboardPage extends StatelessWidget {
  const HealthDashboardPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final db = app.db;
    final key = healthDayKey(db);
    final today = todayKey();
    final daily = db['waterDaily'] as Map?;
    final intake = ((((daily?[key]) as Map?)?['intakeMl']) ?? 0) as num;
    final goal = ((db['waterGoalMl']) ?? 2000) as num;
    final waterPct = goal <= 0 ? 0 : (intake / goal * 100).clamp(0, 100).round();
    final sleepH = (((db['sleep'] as Map?)?[key]) ?? 0) as num;
    final sleepTarget = (((db['preferences'] as Map?)?['sleepGoalHours']) ?? 8) as num;
    final exercises = listOf(db, 'exercises').where((e) => e['date'] == today).toList();
    final exMin = exercises.fold<int>(0, (a, e) => a + ((e['minutes'] ?? 0) as num).toInt());
    final weights = listOf(db, 'weights')..sort((a, b) => ((b['created'] ?? 0) as num).compareTo((a['created'] ?? 0) as num));
    final lastWeight = weights.isEmpty ? null : weights.first;
    final fitlife = db['fitlife'] as Map?;
    final plans = (fitlife?['plans'] as List?) ?? const [];
    final activePlans = plans.whereType<Map>().where((p) => p['active'] == true).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('لوحة الصحة', 'Health dashboard'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        _row([
          _tile(context, tr('الماء', 'Water'), '${intake.round()} ml', '$waterPct%'),
          _tile(context, tr('النوم', 'Sleep'), sleepH > 0 ? '${sleepH.toStringAsFixed(1)} h' : '—', '${tr('الهدف', 'Target')}: $sleepTarget h'),
        ]),
        const SizedBox(height: 10),
        _row([
          _tile(context, tr('تمارين اليوم', 'Exercise today'), '$exMin min', '${exercises.length} ${tr('تمارين', 'sessions')}'),
          _tile(context, tr('آخر وزن', 'Last weight'), lastWeight == null ? '—' : '${lastWeight['kg']} kg', ''),
        ]),
        const SizedBox(height: 10),
        _tile(context, tr('خطط اللياقة النشطة', 'Active fitness plans'), '$activePlans', tr('خطط اللياقة قيد التنفيذ', 'Plans in progress')),
      ],
    );
  }

  Widget _row(List<Widget> children) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(const SizedBox(width: 10));
      out.add(Expanded(child: children[i]));
    }
    return Row(children: out);
  }

  Widget _tile(BuildContext context, String title, String value, String sub) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          if (sub.isNotEmpty) Text(sub, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

String _durationLabel(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60;
  if (h > 0) return '$h ${tr('س', 'h')} $m ${tr('د', 'm')}';
  return '$m ${tr('دقيقة', 'min')}';
}

/// Study summary (web routes['study-dashboard']).
/// The week is the last 7 days by end time, like the web app's weekStart.
class StudyDashboardPage extends StatelessWidget {
  const StudyDashboardPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = studyOf(app.db);
    final tasks = (s['tasks'] as List).whereType<Map>().toList();
    final sessions = (s['sessions'] as List).whereType<Map>().toList();
    final grades = (s['grades'] as List).whereType<Map>().toList();
    final total = tasks.length;
    final done = tasks.where((t) => t['done'] == true).length;
    final remaining = total - done;
    final pct = total == 0 ? 0 : (done / total * 100).round();
    final today = todayKey();
    final weekStart = DateTime.now().millisecondsSinceEpoch - 7 * 86400000;
    final todaySec = sessions.where((x) => x['date'] == today).fold<int>(0, (a, x) => a + ((x['duration'] ?? 0) as num).toInt());
    final weekSec = sessions.where((x) => ((x['endedAt'] ?? 0) as num) >= weekStart).fold<int>(0, (a, x) => a + ((x['duration'] ?? 0) as num).toInt());
    double? avg;
    if (grades.isNotEmpty) {
      avg = grades.fold<double>(0, (a, g) {
        final t = ((g['total'] ?? 0) as num).toDouble();
        return a + (t > 0 ? ((g['score'] ?? 0) as num).toDouble() / t * 100 : 0);
      }) / grades.length;
    }
    final subjects = <String>{
      ...((s['subjects'] as List).map((e) => e.toString())),
      ...tasks.map((t) => (t['subject'] ?? '').toString()).where((x) => x.isNotEmpty),
    }.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('لوحة الدراسة', 'Study dashboard'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('المهام', 'Tasks'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text('$done / $total · ${tr('المتبقي', 'remaining')}: $remaining · $pct%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: pct / 100),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _metric(context, tr('اليوم', 'Today'), _durationLabel(todaySec))),
          const SizedBox(width: 10),
          Expanded(child: _metric(context, tr('آخر 7 أيام', 'Last 7 days'), _durationLabel(weekSec))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _metric(context, tr('الجلسات', 'Sessions'), '${sessions.length}')),
          const SizedBox(width: 10),
          Expanded(child: _metric(context, tr('الدرجات', 'Grades'), '${grades.length}')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _metric(context, tr('متوسط الدرجات', 'Grade average'), avg == null ? '—' : '${avg.toStringAsFixed(1)}%')),
          const SizedBox(width: 10),
          Expanded(child: _metric(context, tr('المواد', 'Subjects'), '$subjects')),
        ]),
      ],
    );
  }

  Widget _metric(BuildContext context, String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}
