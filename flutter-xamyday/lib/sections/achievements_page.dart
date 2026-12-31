import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/life.dart';
import '../core/rewards.dart';

/// Badges, points/level and the achievement book (web: achievementsHTML + study-achievements-book).
class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    final db = app.db;
    final ach = (db['achievements'] is Map) ? db['achievements'] as Map : const {};
    final unlocked = ((ach['unlocked'] is List) ? ach['unlocked'] as List : const []).map((e) => e.toString()).toSet();
    final points = Rewards.balance(db);
    final level = levelOf(points);
    final life = lifeList(db);
    final fmt = (DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(ar ? 'الأوسمة والإنجازات' : 'Achievements', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${ar ? 'المستوى' : 'Level'} ${level.level} · $points ${ar ? 'نقطة' : 'points'}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                const SizedBox(height: 6),
                Text('${ar ? 'النقاط المطلوبة للمستوى التالي' : 'Points for next level'}: ${level.next}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${ar ? 'الأوسمة' : 'Badges'} ${unlocked.length}/${badges.length}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final b in badges)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(unlocked.contains(b.id) ? Icons.emoji_events : Icons.lock_outline),
                    title: Text(ar ? b.nameAr : b.nameEn),
                    subtitle: Text(ar ? b.descAr : b.descEn),
                    trailing: Text(unlocked.contains(b.id) ? (ar ? 'تم الفتح' : 'Unlocked') : (ar ? 'مقفل' : 'Locked')),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ar ? 'دفتر الإنجاز' : 'Achievement book', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (life.isEmpty)
                  Text(ar ? 'لا توجد إنجازات بعد' : 'No achievements yet')
                else
                  for (final e in life)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.workspace_premium_outlined),
                      title: Text((e['title'] ?? '').toString()),
                      subtitle: Text(fmt(DateTime.fromMillisecondsSinceEpoch(((e['completedAt'] ?? 0) as num).toInt()))),
                      trailing: Text('${e['points']} ${ar ? 'نقطة' : 'pts'}'),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
