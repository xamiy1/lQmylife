// Completion dialog and achievement button, ported from the web's completeLife() and the list actions.
import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/life.dart';
import 'common.dart';

/// Web completeLife(). manual mode asks which way to record the completion; the two other modes
/// apply directly. [finish] applies the item's own change (done flag, progress, streak) and returns
/// the badges it unlocked. Returns the badges to show, or null when the user cancelled
/// (finish is then not applied).
Future<List<AchBadge>?> runLifeCompletion(
  BuildContext context,
  AppState app,
  String type,
  Map<String, dynamic> item,
  List<AchBadge> Function() finish,
) async {
  final mode = lifeCompletionMode(app.db);
  bool achievement;
  if (mode == 'auto-achievement') {
    achievement = true;
  } else if (mode == 'normal') {
    achievement = false;
  } else {
    final picked = await _askChoice(context, app, type, item);
    if (picked == null) return null;
    achievement = picked;
  }
  final badges = <AchBadge>[...finish()];
  final res = await applyLifeCompletion(app, type, item, achievement);
  badges.addAll(res.badges);
  app.save();
  return badges;
}

/// Web achievement button on a completed item that has no achievement yet: records it directly.
Future<void> recordLifeAchievementNow(BuildContext context, AppState app, String type, Map<String, dynamic> item) async {
  final res = await addLifeAchievement(app, type, item, normalPoints(app.db, item, type));
  app.save();
  if (context.mounted) {
    showToast(context, res.added ? I18n.t('life_achievement_saved') : I18n.t('life_achievement_exists'));
    for (final b in res.badges) {
      showToast(context, achievementNoticeText(b));
    }
  }
}

/// Type used for the achievement book: goals with type 'project' are recorded as projects.
String lifeTypeForGoal(Map<String, dynamic> g) => g['type'] == 'project' ? 'project' : 'goal';

Future<bool?> _askChoice(BuildContext context, AppState app, String type, Map<String, dynamic> item) {
  final normal = normalPoints(app.db, item, type);
  final achievementPts = (normal * 1.25).round();
  return showDialog<bool>(
    context: context,
    builder: (ctx) {
      var choice = true; // web: achievement is selected by default
      return StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(I18n.t('life_confirm_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((item['title'] ?? item['name'] ?? '').toString()),
              const SizedBox(height: 6),
              Text(I18n.t('life_confirm_hint')),
              const SizedBox(height: 4),
              Text(
                '${I18n.t('life_choice_normal')}: $normal ${I18n.t('points')} · '
                '${I18n.t('achievement')}: $achievementPts ${I18n.t('points')}',
                style: const TextStyle(fontSize: 12),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: true,
                groupValue: choice,
                title: Text(I18n.t('life_choice_achievement')),
                onChanged: (v) => setLocal(() => choice = v ?? true),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: false,
                groupValue: choice,
                title: Text(I18n.t('life_choice_normal')),
                onChanged: (v) => setLocal(() => choice = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, choice), child: Text(I18n.t('save'))),
          ],
        ),
      );
    },
  );
}
