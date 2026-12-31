import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/util.dart';
import 'health_page.dart' show tr, healthDayKey, waterUnitText;
import '../core/i18n.dart';
import 'study_page.dart' show studyOf;

/// Health dashboard (web routes['health-dashboard']): water ring, six indicator tiles, weekly water bars.
class HealthDashboardPage extends StatelessWidget {
  const HealthDashboardPage({super.key, required this.app});
  final AppState app;

  static const List<String> _weekAr = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
  static const List<String> _weekEn = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  // Web: a number is shown as an integer when whole, otherwise with one decimal.
  static String _fmt(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);

  static double _intakeOf(Map daily, String key) {
    final r = daily[key];
    if (r is Map && r['intakeMl'] is num) {
      final v = (r['intakeMl'] as num).toDouble();
      return v < 0 ? 0 : v;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final db = app.db;
    final prefs = (db['preferences'] as Map?) ?? const {};
    final unit = (prefs['healthWaterUnit'] ?? 'ml').toString();
    final goalRaw = db['waterGoalMl'];
    final goal = (goalRaw is num && goalRaw > 0) ? goalRaw.toDouble() : 2000.0;
    final dayKey = healthDayKey(db);
    final today = todayKey();
    final daily = (db['waterDaily'] as Map?) ?? const {};
    final intake = _intakeOf(daily, dayKey);
    final pct = (intake / goal * 100).round().clamp(0, 100);
    final sleepRaw = ((db['sleep'] as Map?) ?? const {})[today];
    final todaySleep = sleepRaw is num && sleepRaw > 0 ? sleepRaw.toDouble() : 0.0;
    final exerciseToday = listOf(db, 'exercises').where((e) => e['date'] == today).length;
    final weights = listOf(db, 'weights')..sort((a, b) => ((b['created'] ?? 0) as num).compareTo((a['created'] ?? 0) as num));
    final lastWeight = weights.isEmpty ? null : weights.first;
    final fitlife = (db['fitlife'] as Map?) ?? const {};
    final activePlans = ((fitlife['plans'] as List?) ?? const []).whereType<Map>().where((p) => p['active'] == true).length;
    final completedWeeks = ((fitlife['completedWeeks'] as Map?) ?? const {}).length;
    final healthAch = listOf(db, 'lifeAchievements').where((a) {
      final t = (a['sourceType'] ?? '').toString();
      return t.startsWith('health-') || t == 'fitness-plan';
    }).length;

    final now = DateTime.now();
    final week = <({String label, double value})>[];
    for (var i = 6; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i, now.hour, now.minute, now.second);
      week.add((
        label: (I18n.ar ? _weekAr : _weekEn)[d.weekday % 7],
        value: _intakeOf(daily, healthDayKey(db, d)),
      ));
    }
    var maxWater = goal;
    for (final w in week) {
      if (w.value > maxWater) maxWater = w.value;
    }
    if (maxWater < 1) maxWater = 1;
    final weekTotal = week.fold<double>(0, (a, w) => a + w.value);
    final remaining = goal - intake < 0 ? 0.0 : goal - intake;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الصحة واللياقة', 'Health & Fitness'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(tr('نظرة مختصرة على نشاطك ومؤشراتك الصحية', 'A concise overview of your health and activity.'),
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(value: pct / 100, strokeWidth: 10),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('$pct%', style: const TextStyle(fontWeight: FontWeight.w900)),
                        Text(tr('من الهدف', 'of goal'), style: const TextStyle(fontSize: 10)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(waterUnitText(intake, unit), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                      Text('${tr('من هدف يومي قدره', 'of a daily goal of')} ${waterUnitText(goal, unit)}'),
                      Text('${tr('المتبقي', 'Remaining')}: ${waterUnitText(remaining, unit)}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Text(tr('مؤشرات اليوم', 'Today’s indicators'), style: const TextStyle(fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('${now.day}/${now.month}', style: Theme.of(context).textTheme.bodySmall),
        ]),
        const SizedBox(height: 8),
        _pair(
          _tile(context, tr('النوم', 'Sleep'), todaySleep > 0 ? '${_fmt(todaySleep)} ${tr('ساعة', 'hrs')}' : '—',
              tr('مدة النوم المسجلة اليوم', 'Sleep duration recorded today')),
          _tile(context, tr('التمارين', 'Exercise'), '$exerciseToday', tr('تسجيلات التمرين اليوم', 'Exercise entries today')),
        ),
        _pair(
          _tile(
            context,
            tr('آخر وزن', 'Latest weight'),
            lastWeight == null ? '—' : '${_fmt((lastWeight['kg'] as num).toDouble())} ${tr('كغ', 'kg')}',
            lastWeight == null
                ? tr('لا توجد قراءة مسجلة', 'No reading recorded')
                : formatDateTime((lastWeight['created'] as num).toInt()),
          ),
          _tile(context, tr('الخطط النشطة', 'Active plans'), '$activePlans', tr('خطط التمرين المفعّلة', 'Workout plans currently active')),
        ),
        _pair(
          _tile(context, tr('أسابيع مكتملة', 'Completed weeks'), '$completedWeeks', tr('إجمالي الأسابيع المكتملة', 'Total completed weeks')),
          _tile(context, tr('الإنجازات', 'Achievements'), '$healthAch', tr('إنجازات الصحة واللياقة', 'Health and fitness achievements')),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(tr('استهلاك الماء خلال الأسبوع', 'Weekly water intake'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text(waterUnitText(weekTotal, unit)),
                ]),
                const SizedBox(height: 10),
                SizedBox(
                  height: 120,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final w in week)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    heightFactor: (() {
                                      final h = (w.value / maxWater * 100).round();
                                      final v = (w.value > 0 && h < 4) ? 4 : h;
                                      return v / 100;
                                    })(),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.primary,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(w.label, style: const TextStyle(fontSize: 10)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr('يعرض هذا الملخص بياناتك المسجلة فقط، دون روابط أو إجراءات مباشرة.',
              'This dashboard summarizes recorded data only, without direct links or actions.'),
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _pair(Widget a, Widget b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
    );
  }

  Widget _tile(BuildContext context, String title, String value, String note) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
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
