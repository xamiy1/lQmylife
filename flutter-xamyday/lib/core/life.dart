// Life achievements, ported from the web app's ensureLife / normalPoints / addLifeAchievement.
import 'dart:math';

import 'achievements.dart';
import 'app_state.dart';
import 'i18n.dart';
import 'rewards.dart';
import 'util.dart';

List<Map<String, dynamic>> lifeList(Map<String, dynamic> db) {
  if (db['lifeAchievements'] is! List) db['lifeAchievements'] = <dynamic>[];
  return (db['lifeAchievements'] as List).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
}

Map<String, dynamic> _prefs(Map<String, dynamic> db) {
  if (db['preferences'] is! Map) db['preferences'] = <String, dynamic>{};
  return db['preferences'] as Map<String, dynamic>;
}

/// Normal points for an item: preferences.lifeNormalPoints (default 10), 20 for a high-priority task.
int normalPoints(Map<String, dynamic> db, Map<String, dynamic> item, String type) {
  var n = (_prefs(db)['lifeNormalPoints'] is num) ? (_prefs(db)['lifeNormalPoints'] as num).toInt() : 10;
  if (n == 0) n = 10;
  if (type == 'task' && item['priority'] == 'high') n = 20;
  return n;
}

/// Records an achievement for a task, goal or project (web addLifeAchievement).
/// added=false when this source was already recorded. badges = badges unlocked by this call.
Future<LifeResult> addLifeAchievement(AppState app, String type, Map<String, dynamic> item, int normal) async {
  final db = app.db;
  final sid = item['id'].toString();
  final list = lifeList(db);
  if (list.any((x) => x['sourceType'] == type && x['sourceId'] == sid)) return LifeResult(added: false);
  final pts = (normal * 1.25).round();
  final entry = <String, dynamic>{
    'id': uid(),
    'sourceType': type,
    'sourceId': sid,
    'title': (item['title'] ?? item['name'] ?? '').toString(),
    'completedAt': DateTime.now().millisecondsSinceEpoch,
    'normalPoints': normal,
    'points': pts,
  };
  (db['lifeAchievements'] as List).insert(0, entry);
  item['lifeAchievementId'] = entry['id'];
  final int reward = item['lifeRewardClaimed'] == true ? max(0, pts - normal) : pts;
  item['lifeRewardClaimed'] = true;
  app.save();
  if (reward > 0) {
    await Rewards.add(app, reward, 'life-achievement-$type', claimId: '${type}_${sid}_achievement');
  }
  var badges = <AchBadge>[];
  if (type == 'task') {
    badges = recordTaskDone(db);
  }
  if (type == 'goal' || type == 'project') {
    badges = recordGoalDone(db, item['id'].toString());
  }
  app.save();
  return LifeResult(added: true, badges: badges);
}

class LifeResult {
  LifeResult({required this.added, this.badges = const []});
  final bool added;
  final List<AchBadge> badges;
}

String achievementNoticeText(AchBadge b) =>
    '${I18n.ar ? 'إنجاز جديد: ' : 'Achievement unlocked: '}${I18n.ar ? b.nameAr : b.nameEn}';

/// preferences.lifeCompletionMode: manual (ask each time) | auto-achievement | normal.
String lifeCompletionMode(Map<String, dynamic> db) {
  final m = _prefs(db)['lifeCompletionMode'];
  return m is String && m.isNotEmpty ? m : 'manual';
}

/// Web completeLife() outcome, after the user (or the mode) chose a completion type.
/// achievement=true records a life achievement (addLifeAchievement); false records a normal
/// completion and pays the normal points once (lifeRewardClaimed).
Future<LifeResult> applyLifeCompletion(AppState app, String type, Map<String, dynamic> item, bool achievement) async {
  if (achievement) return addLifeAchievement(app, type, item, normalPoints(app.db, item, type));
  if (item['lifeRewardClaimed'] != true) {
    final pts = normalPoints(app.db, item, type);
    item['lifeRewardClaimed'] = true;
    app.save();
    await Rewards.add(app, pts, 'life-completion-$type', claimId: '${type}_${item['id']}_life');
  }
  return LifeResult(added: false);
}
