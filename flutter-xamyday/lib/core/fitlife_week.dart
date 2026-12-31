// Weekly FitLife completion, ported from the web's checkPlanWeek() and its dialog outcome.
import 'app_state.dart';
import 'rewards.dart';
import 'util.dart';

const List<String> fitWeekKeys = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

Map<String, dynamic> _fit(Map<String, dynamic> db) {
  if (db['fitlife'] is! Map) db['fitlife'] = <String, dynamic>{};
  final f = db['fitlife'] as Map<String, dynamic>;
  if (f['plans'] is! List) f['plans'] = <dynamic>[];
  if (f['todayDone'] is! Map) f['todayDone'] = <String, dynamic>{};
  if (f['completedWeeks'] is! Map) f['completedWeeks'] = <String, dynamic>{};
  return f;
}

/// Web getWeekStartIndex(): preferences.weekStart sunday (0), monday (1) or saturday (6).
int weekStartIndex(Map<String, dynamic> db) {
  final v = (db['preferences'] is Map) ? (db['preferences'] as Map)['weekStart'] : null;
  return v == 'monday' ? 1 : (v == 'saturday' ? 6 : 0);
}

/// Web weekStartDate(): local midnight of the first day of the week containing [d].
DateTime weekStartDate(DateTime d, int startIdx) {
  final x = DateTime(d.year, d.month, d.day);
  final back = ((x.weekday % 7) - startIdx + 7) % 7; // Dart: Mon=1..Sun=7, so %7 gives Sunday=0 as in JS
  return DateTime(x.year, x.month, x.day - back);
}

/// Web checkPlanWeek(): returns the week key ("<planId>_<weekStart>") when every scheduled exercise
/// of the plan's current week is ticked and the week is not recorded yet. Otherwise null.
String? completedPlanWeek(Map<String, dynamic> db, Map<String, dynamic> plan, DateTime now) {
  if (plan['active'] != true) return null;
  final f = _fit(db);
  final startIdx = weekStartIndex(db);
  final start = weekStartDate(now, startIdx);
  final wk = '${plan['id']}_${todayKey(start)}';
  if ((f['completedWeeks'] as Map).containsKey(wk)) return null;
  final days = (plan['days'] is Map) ? plan['days'] as Map : <dynamic, dynamic>{};
  final training = fitWeekKeys.where((k) => (days[k] is List) && (days[k] as List).isNotEmpty).toList();
  if (training.isEmpty) return null;
  final done = f['todayDone'] as Map;
  for (final k in training) {
    final offset = (fitWeekKeys.indexOf(k) - startIdx + 7) % 7;
    final date = DateTime(start.year, start.month, start.day + offset);
    if (date.isAfter(now)) return null; // a scheduled day of this week is still ahead
    final sd = plan['startDate'];
    if (sd is num) {
      final s = DateTime.fromMillisecondsSinceEpoch(sd.toInt());
      if (date.isBefore(DateTime(s.year, s.month, s.day))) continue; // day before the plan started
    }
    final dk = todayKey(date);
    final list = days[k] as List;
    for (var i = 0; i < list.length; i++) {
      if (done['${plan['id']}_${dk}_${k}_$i'] != true) return null;
    }
  }
  return wk;
}

/// Records the outcome: completedWeeks entry, achievement (achievement choice only, once per week),
/// and the points (100 for achievement, 70 for normal), claimed once per week.
Future<void> recordPlanWeek(
  AppState app,
  Map<String, dynamic> plan,
  String wk,
  bool achievement,
  String weekLabel,
) async {
  final f = _fit(app.db);
  final choice = achievement ? 'achievement' : 'normal';
  (f['completedWeeks'] as Map)[wk] = {
    'planId': plan['id'],
    'completedAt': DateTime.now().millisecondsSinceEpoch,
    'choice': choice,
  };
  final claim = 'health_fit_week_$wk';
  final list = app.db['lifeAchievements'] is List ? app.db['lifeAchievements'] as List : <dynamic>[];
  app.db['lifeAchievements'] = list;
  if (achievement && !list.any((a) => a is Map && a['sourceId'] == claim)) {
    list.insert(0, {
      'id': uid(),
      'sourceType': 'fitness-plan',
      'sourceId': claim,
      'title': '${plan['name']} · $weekLabel',
      'completedAt': DateTime.now().millisecondsSinceEpoch,
      'points': 100,
    });
  }
  app.save();
  await Rewards.add(app, achievement ? 100 : 70, 'health-fitness-week-$choice', claimId: claim);
  app.save();
}
