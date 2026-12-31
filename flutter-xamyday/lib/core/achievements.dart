// Badges and levels, ported from the web app (ACHIEVEMENTS, achievementState, checkAchievementUnlocks, getLevel).
import 'dart:math';

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class AchBadge {
  const AchBadge(this.id, this.nameAr, this.nameEn, this.descAr, this.descEn, this.test);
  final String id;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final bool Function(AchStats a) test;
}

class AchStats {
  const AchStats({required this.completedTasks, required this.completedGoals, required this.streak});
  final int completedTasks;
  final int completedGoals;
  final int streak;
}

/// Same six badges, same thresholds, same order as the web ACHIEVEMENTS list.
final List<AchBadge> badges = [
  AchBadge('first_task', 'بداية موفقة', 'First Step', 'أكمل أول مهمة', 'Complete your first task', (a) => a.completedTasks >= 1),
  AchBadge('five_tasks', 'نشاط متزايد', 'Getting Things Done', 'أكمل 5 مهام', 'Complete 5 tasks', (a) => a.completedTasks >= 5),
  AchBadge('seven_day_streak', 'استمرارية رائعة', '7-Day Streak', 'أنجز مهامًا 7 أيام متتالية', 'Complete tasks 7 days in a row', (a) => a.streak >= 7),
  AchBadge('thirty_tasks', 'إنجاز مميز', 'Diamond Achiever', 'أكمل 30 مهمة', 'Complete 30 tasks', (a) => a.completedTasks >= 30),
  AchBadge('hundred_tasks', 'أسطورة الإنجاز', 'Legend', 'أكمل 100 مهمة', 'Complete 100 tasks', (a) => a.completedTasks >= 100),
  AchBadge('ten_goals', 'صائد الأهداف', 'Goal Hunter', 'أكمل 10 أهداف', 'Finish 10 goals', (a) => a.completedGoals >= 10),
];

Map<String, dynamic> _achOf(Map<String, dynamic> db) {
  if (db['achievements'] is! Map) db['achievements'] = <String, dynamic>{};
  final a = db['achievements'] as Map;
  if (a['unlocked'] is! List) a['unlocked'] = <dynamic>[];
  if (a['days'] is! List) a['days'] = <dynamic>[];
  if (a['completedGoals'] is! List) a['completedGoals'] = <dynamic>[];
  return a.cast<String, dynamic>();
}

/// Consecutive days with completed tasks, ending today or yesterday (web achievementState()).
int _streak(List<String> rawDays, DateTime now) {
  final days = rawDays.toSet().toList()..sort();
  if (days.isEmpty) return 0;
  final cursor = DateTime(now.year, now.month, now.day);
  var last = days.last;
  if (last != _key(cursor)) {
    final yesterday = _key(DateTime(cursor.year, cursor.month, cursor.day - 1));
    last = last == yesterday ? yesterday : '';
  }
  if (last.isEmpty) return 0;
  var d = DateTime.parse('${last}T00:00:00');
  var streak = 0;
  for (var i = days.length - 1; i >= 0; i--) {
    if (days[i] != _key(d)) break;
    streak++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return streak;
}

AchStats achStats(Map<String, dynamic> db, [DateTime? now]) {
  final a = _achOf(db);
  final tasks = db['tasks'] is List ? (db['tasks'] as List).whereType<Map>().where((t) => t['done'] == true).length : 0;
  return AchStats(
    completedTasks: tasks,
    completedGoals: (a['completedGoals'] as List).length,
    streak: _streak((a['days'] as List).map((e) => e.toString()).toList(), now ?? DateTime.now()),
  );
}

/// Unlocks every badge whose condition is now met and returns the newly unlocked ones.
List<AchBadge> _checkUnlocks(Map<String, dynamic> db) {
  final a = _achOf(db);
  final stats = achStats(db);
  final fresh = <AchBadge>[];
  final unlocked = a['unlocked'] as List;
  for (final b in badges) {
    if (!unlocked.contains(b.id) && b.test(stats)) {
      unlocked.add(b.id);
      fresh.add(b);
    }
  }
  return fresh;
}

/// Called when a task is completed (web recordTaskAchievement).
List<AchBadge> recordTaskDone(Map<String, dynamic> db) {
  final a = _achOf(db);
  final today = _key(DateTime.now());
  final days = a['days'] as List;
  if (!days.contains(today)) days.add(today);
  return _checkUnlocks(db);
}

/// Called when a goal reaches 100% (web recordGoalAchievement).
List<AchBadge> recordGoalDone(Map<String, dynamic> db, String goalId) {
  final a = _achOf(db);
  final done = a['completedGoals'] as List;
  if (goalId.isNotEmpty && !done.contains(goalId)) done.add(goalId);
  return _checkUnlocks(db);
}

/// Level math from the web app: threshold(i) = round(1000 * 1.2^(i-1)), 20 levels max.
int levelThreshold(int level) => (1000 * pow(1.2, max(0, level - 1))).round();

class LevelInfo {
  const LevelInfo({required this.level, required this.earned, required this.points, required this.next});
  final int level;
  final int earned;
  final int points;
  final int next;
}

LevelInfo levelOf(int points) {
  var lvl = 0;
  var total = 0;
  for (var i = 1; i <= 20; i++) {
    final cost = levelThreshold(i);
    if (points >= total + cost) {
      total += cost;
      lvl = i;
    } else {
      break;
    }
  }
  final shown = min(20, lvl + 1);
  return LevelInfo(level: shown, earned: total, points: points, next: levelThreshold(shown));
}
