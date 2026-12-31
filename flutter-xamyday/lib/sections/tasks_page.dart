import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/life.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'life_completion.dart';

const List<String> priorityKeys = ['ui', 'un', 'ni', 'nn'];

Color priorityColor(String p) {
  switch (p) {
    case 'ui':
      return const Color(0xFFE53935);
    case 'un':
      return const Color(0xFFFB8C00);
    case 'ni':
      return const Color(0xFF1E88E5);
    default:
      return const Color(0xFF8E8E93);
  }
}

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.app});
  final AppState app;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String _period = 'all';
  final TextEditingController _title = TextEditingController();
  final TextEditingController _search = TextEditingController();
  String _filter = 'all';
  String? _draftPriority;
  DateTime? _dueDate = DateTime.now();
  TimeOfDay? _dueTime;

  List<Map<String, dynamic>> get _tasks => listOf(widget.app.db, 'tasks');

  Future<void> _add() async {
    final v = _title.text.trim();
    if (v.isEmpty) return _toast(I18n.t('write_task'));
    if (_draftPriority == null) return _toast(I18n.t('priority_required'));
    if (_dueTime != null && _dueDate == null) {
      return _toast(I18n.ar ? 'حدد تاريخًا مع وقت التنفيذ' : 'Choose a date when entering a time');
    }
    int? dueAt;
    if (_dueDate != null) {
      final t = _dueTime ?? const TimeOfDay(hour: 23, minute: 59);
      dueAt = DateTime(_dueDate!.year, _dueDate!.month, _dueDate!.day, t.hour, t.minute).millisecondsSinceEpoch;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final list = (widget.app.db['tasks'] as List);
    list.insert(0, {
      'id': uid(),
      'title': v,
      'done': false,
      'priority': _draftPriority,
      'created': now,
      'createdAt': now,
      'dueAt': dueAt,
      'completedAt': null,
    });
    _title.clear();
    setState(() {
      _draftPriority = null;
    });
    widget.app.save();
    _toast(I18n.t('taskAdded'));
  }

  void _toast(String m) => showToast(context, m);

  Future<void> _toggle(Map<String, dynamic> task) async {
    if (task['done'] == true) {
      task['done'] = false;
      task.remove('completedAt');
      widget.app.save();
      setState(() {});
      return;
    }
    // Web completeLife(): the completion dialog runs first; cancel leaves the task open.
    final badges = await runLifeCompletion(context, widget.app, 'task', task, () {
      task['done'] = true;
      task['completedAt'] = DateTime.now().millisecondsSinceEpoch;
      return recordTaskDone(widget.app.db); // web recordTaskAchievement()
    });
    if (badges == null || !mounted) return;
    widget.app.save();
    setState(() {});
    for (final b in badges) {
      _toast(achievementNoticeText(b));
    }
  }

  Future<void> _achieve(Map<String, dynamic> task) async {
    await recordLifeAchievementNow(context, widget.app, 'task', task);
    if (mounted) setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> task) async {
    final ok = await confirmDialog(context, I18n.t('delete'), I18n.t('deleteConfirm'));
    if (!ok) return;
    (widget.app.db['tasks'] as List).removeWhere((x) => x is Map && x['id'] == task['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    var items = filterList(_tasks, _search.text, ['title'])
        .where((x) => inLifePeriod(x['createdAt'] ?? x['created'], _period))
        .toList();
    if (_filter != 'all') items = items.where((t) => t['priority'] == _filter).toList();
    final now = DateTime.now().millisecondsSinceEpoch;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('tasks'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (_) => setState(() {})),
        const SizedBox(height: 6),
        LifePeriodPicker(value: _period, onChanged: (v) => setState(() => _period = v)),
        const SizedBox(height: 12),
        Text(I18n.t('priority_filter')),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              label: Text(I18n.t('priority_all')),
              selected: _filter == 'all',
              onSelected: (_) => setState(() => _filter = 'all'),
            ),
            for (final k in priorityKeys)
              ChoiceChip(
                avatar: CircleAvatar(backgroundColor: priorityColor(k), radius: 5),
                label: Text(I18n.t('priority_${k}_short')),
                selected: _filter == k,
                onSelected: (_) => setState(() => _filter = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _title,
                  decoration: InputDecoration(hintText: I18n.t('new_task'), border: const OutlineInputBorder()),
                  onSubmitted: (_) => _add(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.event),
                        label: Text(_dueDate == null
                            ? I18n.t('due_date')
                            : '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _dueDate ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) setState(() => _dueDate = picked);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule),
                        label: Text(_dueTime == null ? I18n.t('due_time') : _dueTime!.format(context)),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: _dueTime ?? const TimeOfDay(hour: 23, minute: 59),
                          );
                          if (picked != null) setState(() => _dueTime = picked);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(I18n.t('priority_required')),
                const SizedBox(height: 6),
                for (final k in priorityKeys)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: k,
                    groupValue: _draftPriority,
                    toggleable: true,
                    title: Text(I18n.t('priority_$k')),
                    subtitle: Text(I18n.t('priority_${k}_hint')),
                    secondary: CircleAvatar(backgroundColor: priorityColor(k), radius: 7),
                    onChanged: (v) => setState(() => _draftPriority = v),
                  ),
                const SizedBox(height: 6),
                FilledButton(onPressed: _add, child: Text('+ ${I18n.t('add')}')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(I18n.t('no_tasks'))
        else
          for (final tk in items) _taskTile(tk, now, ar),
      ],
    );
  }

  Widget _taskTile(Map<String, dynamic> tk, int now, bool ar) {
    final created = (tk['createdAt'] ?? tk['created'] ?? now) as int;
    final due = (tk['dueAt'] ?? 0) as int;
    final done = tk['done'] == true;
    final late = !done && due > 0 && now > due;
    String status = '';
    if (due > 0) {
      status = done
          ? I18n.t('completed')
          : late
              ? I18n.t('overdue')
              : now >= due
                  ? I18n.t('due_now')
                  : I18n.t('upcoming');
    }
    final priority = tk['priority'] as String?;
    final completedAt = tk['completedAt'];
    return Card(
      child: ListTile(
        leading: Checkbox(value: done, onChanged: (_) => _toggle(tk)),
        title: Text(
          tk['title'].toString(),
          style: TextStyle(decoration: done ? TextDecoration.lineThrough : null),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (due > 0)
              Text('${I18n.t('due')}${formatDateTime(due)} · $status',
                  style: TextStyle(color: late ? Colors.red : null)),
            if (done && completedAt is int)
              Text('${I18n.t('time_from_creation')}${formatDuration(completedAt - created, ar)}'),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (done && tk['lifeAchievementId'] == null)
              TextButton(onPressed: () => _achieve(tk), child: Text(I18n.t('life_achievement_btn'))),
            if (priority != null && priorityKeys.contains(priority))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor(priority).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(I18n.t('priority_${priority}_short'),
                    style: TextStyle(color: priorityColor(priority), fontSize: 12)),
              ),
            IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(tk)),
          ],
        ),
      ),
    );
  }
}
