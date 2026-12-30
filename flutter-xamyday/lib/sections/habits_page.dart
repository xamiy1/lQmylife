import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';

class HabitsPage extends StatefulWidget {
  const HabitsPage({super.key, required this.app});
  final AppState app;

  @override
  State<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends State<HabitsPage> {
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
  void _toggle(Map<String, dynamic> h) {
    final today = todayKey();
    if (h['done'] != true) {
      h['done'] = true;
      if (h['lastDone'] != today) {
        final y = DateTime.now().subtract(const Duration(days: 1));
        final yesterday = todayKey(y);
        final streak = (h['streak'] ?? 0) as int;
        h['streak'] = h['lastDone'] == yesterday ? streak + 1 : 1;
        h['lastDone'] = today;
      }
    } else {
      h['done'] = false;
      h['lastDone'] = null;
    }
    widget.app.save();
    setState(() {});
  }

  void _delete(Map<String, dynamic> h) {
    (widget.app.db['habits'] as List).removeWhere((x) => x is Map && x['id'] == h['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = filterList(listOf(widget.app.db, 'habits'), _search.text, ['name']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('habits'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (_) => setState(() {})),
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
