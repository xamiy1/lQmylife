import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../core/achievements.dart';
import '../core/life.dart';
import 'common.dart';
import 'life_completion.dart';

class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key, required this.app});
  final AppState app;

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
  String _period = 'all';
  final TextEditingController _name = TextEditingController();
  final TextEditingController _search = TextEditingController();

  void _add() {
    final v = _name.text.trim();
    if (v.isEmpty) return showToast(context, I18n.t('write_name'));
    (widget.app.db['habits'] as List).insert(0, {
      'id': uid(),
      'name': v,
      'done': false,
      'streak': 0,
      'lastDone': null,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _name.clear();
    widget.app.save();
    setState(() {});
    showToast(context, I18n.t('habitAdded'));
  }

  // Same streak rule as the web app: done yesterday -> streak+1, else 1.
  Future<void> _toggle(Map<String, dynamic> h) async {
    final today = todayKey();
    if (h['done'] == true) {
      h['done'] = false;
      h['lastDone'] = null;
      widget.app.save();
      setState(() {});
      return;
    }
    // Web completeLife(): the completion dialog runs first; cancel leaves the habit open.
    final badges = await runLifeCompletion(context, widget.app, 'habits', h, () {
      h['done'] = true;
      if (h['lastDone'] != today) {
        final y = DateTime.now().subtract(const Duration(days: 1));
        final yesterday = todayKey(y);
        final streak = (h['streak'] ?? 0) as int;
        h['streak'] = h['lastDone'] == yesterday ? streak + 1 : 1;
        h['lastDone'] = today;
      }
      return <AchBadge>[];
    });
    if (badges == null || !mounted) return;
    widget.app.save();
    setState(() {});
    for (final b in badges) {
      showToast(context, achievementNoticeText(b));
    }
  }

  Future<void> _achieve(Map<String, dynamic> h) async {
    await recordLifeAchievementNow(context, widget.app, 'habits', h);
    if (mounted) setState(() {});
  }

  void _delete(Map<String, dynamic> h) {
    (widget.app.db['habits'] as List).removeWhere((x) => x is Map && x['id'] == h['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = filterList(listOf(widget.app.db, 'habits'), _search.text, ['name'])
        .where((x) => inLifePeriod(x['created'], _period))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('habits'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (_) => setState(() {})),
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
                    controller: _name,
                    decoration: InputDecoration(hintText: I18n.t('new_habit'), border: const OutlineInputBorder()),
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
        if (items.isEmpty) EmptyState(I18n.t('no_habits')),
        for (final h in items)
          Card(
            child: ListTile(
              leading: Checkbox(value: h['done'] == true, onChanged: (_) => _toggle(h)),
              title: Text(h['name'].toString()),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (h['done'] == true && h['lifeAchievementId'] == null)
                    TextButton(onPressed: () => _achieve(h), child: Text(I18n.t('life_achievement_btn'))),
                  if (((h['streak'] ?? 0) as int) > 1)
                    Chip(label: Text('${h['streak']}')),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(h)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
