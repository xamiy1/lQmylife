import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/life.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'life_completion.dart';

class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key, required this.app});
  final AppState app;

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  String _period = 'all';
  final TextEditingController _title = TextEditingController();
  String _query = '';

  void _add() {
    final v = _title.text.trim();
    if (v.isEmpty) return showToast(context, I18n.t('write_name'));
    (widget.app.db['goals'] as List).insert(0, {
      'id': uid(),
      'title': v,
      'progress': 0,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _title.clear();
    widget.app.save();
    setState(() {});
    showToast(context, I18n.t('goal_added'));
  }

  Future<void> _change(Map<String, dynamic> g, int delta) async {
    final p = ((g['progress'] ?? 0) as num).toInt();
    final next = (p + delta).clamp(0, 100).toInt();
    g['progress'] = next;
    // Web: reaching 100 through +10 runs completeLife(). Cancel keeps progress at 100, not done.
    if (delta > 0 && next >= 100 && g['done'] != true) {
      final badges = await runLifeCompletion(context, widget.app, lifeTypeForGoal(g), g, () {
        g['done'] = true;
        return recordGoalDone(widget.app.db, g['id'].toString()); // web recordGoalAchievement()
      });
      widget.app.save();
      if (!mounted) return;
      setState(() {});
      for (final b in badges ?? const <AchBadge>[]) {
        showToast(context, achievementNoticeText(b));
      }
      return;
    }
    widget.app.save();
    setState(() {});
  }

  Future<void> _achieve(Map<String, dynamic> g) async {
    await recordLifeAchievementNow(context, widget.app, lifeTypeForGoal(g), g);
    if (mounted) setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> g) async {
    final ok = await confirmDialog(context, I18n.t('delete'), I18n.t('deleteConfirm'));
    if (!ok) return;
    (widget.app.db['goals'] as List).removeWhere((x) => x is Map && x['id'] == g['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = filterList(listOf(widget.app.db, 'goals'), _query, ['title'])
        .where((x) => inLifePeriod(x['created'], _period))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('goals'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 6),
        LifePeriodPicker(value: _period, onChanged: (v) => setState(() => _period = v)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _title,
                    decoration: InputDecoration(hintText: I18n.t('goal_name'), border: const OutlineInputBorder()),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _add, child: Text(I18n.t('add'))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty) EmptyState(I18n.t('no_goals')),
        for (final g in items)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(g['title'].toString(),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                      if (g['done'] == true && g['lifeAchievementId'] == null)
                        TextButton(onPressed: () => _achieve(g), child: Text(I18n.t('life_achievement_btn'))),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(g)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: ((g['progress'] ?? 0) as num).toDouble() / 100),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('${I18n.t('goal_progress')}: ${g['progress'] ?? 0}%'),
                      const Spacer(),
                      TextButton(onPressed: () => _change(g, 10), child: const Text('+10%')),
                      TextButton(onPressed: () => _change(g, -10), child: const Text('-10%')),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
