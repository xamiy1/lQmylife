// Life list pages: tasks, habits, notes and goals. Ported from the web's renderList()
// (life-app/index.html, the last definition of routes.tasks / habits / notes / goals).
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/life.dart';
import '../core/util.dart';
import 'common.dart';
import 'life_completion.dart';

/// Web PRIORITY_KEYS order. The web shows the raw key (ui, un, ni, nn) on the task line.
const List<String> priorityKeys = ['ui', 'un', 'ni', 'nn'];

const _wdAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _wdEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _moAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const _moEn = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// Web arFullTime(): long weekday, 2-digit day, long month, year, hour and minute.
/// Close to the browser's Intl output; the exact punctuation may differ slightly.
String lifeFullTime(int ms, bool ar) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final pm = d.hour >= 12;
  if (ar) {
    return '${_wdAr[d.weekday - 1]}، ${_two(d.day)} ${_moAr[d.month - 1]} ${d.year}، '
        '${_two(h12)}:${_two(d.minute)} ${pm ? 'م' : 'ص'}';
  }
  return '${_wdEn[d.weekday - 1]}, ${_moEn[d.month - 1]} ${_two(d.day)}, ${d.year}, '
      '${_two(h12)}:${_two(d.minute)} ${pm ? 'PM' : 'AM'}';
}

/// Web Number(v) || 0.
num _numOf(Object? v) => v is num ? v : (num.tryParse((v ?? 0).toString()) ?? 0);

String _str(Object? v) => (v ?? '').toString();

String _fmtNum(num v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

/// The field that holds the item's text (web cfg.name).
String _textKey(String type) {
  switch (type) {
    case 'habits':
      return 'name';
    case 'notes':
      return 'body';
    default:
      return 'title';
  }
}

/// Web completeLife/addLifeAchievement type: goals are recorded as goal or project.
String _lifeType(String listType, Map<String, dynamic> x) {
  if (listType == 'goals') return x['type'] == 'project' ? 'project' : 'goal';
  return listType;
}

/// Web periodFilter name: title || name || body.
String _nameOf(Map<String, dynamic> x) {
  for (final k in ['title', 'name', 'body']) {
    final v = _str(x[k]);
    if (v.isNotEmpty) return v;
  }
  return '';
}

/// Web habit streak rule (inside completeLife's finish): done yesterday -> +1, else 1.
void _finishHabit(Map<String, dynamic> x) {
  final today = todayKey();
  if (x['lastDone'] != today) {
    final yesterday = todayKey(DateTime.now().subtract(const Duration(days: 1)));
    final streak = _numOf(x['streak']);
    x['streak'] = x['lastDone'] == yesterday ? streak + 1 : 1;
    x['lastDone'] = today;
  }
}

String _pageTitle(String type) {
  switch (type) {
    case 'habits':
      return I18n.t('habits');
    case 'notes':
      return I18n.t('notes');
    case 'goals':
      return I18n.t('goals');
    default:
      return I18n.t('tasks');
  }
}

class LifeListPage extends StatefulWidget {
  const LifeListPage({super.key, required this.app, required this.type});
  final AppState app;

  /// tasks | habits | notes | goals (the web renderList type).
  final String type;

  @override
  State<LifeListPage> createState() => _LifeListPageState();
}

class _LifeListPageState extends State<LifeListPage> {
  String _query = '';
  String _period = 'all';

  /// Web body.tasks-compact: applies to every .item row (padding 9px 14px, smaller checks, 6px gaps).
  bool get _compact {
    final p = widget.app.db['preferences'];
    return p is Map && p['taskView'] == 'compact';
  }

  void _save() {
    widget.app.save();
    setState(() {});
  }

  List<Map<String, dynamic>> _items() {
    final q = _query.trim().toLowerCase();
    return listOf(widget.app.db, widget.type).where((x) {
      if (widget.type == 'goals') {
        final t = x['type'] ?? 'goal';
        if (t != 'goal' && t != 'project') return false;
      }
      final name = _nameOf(x).toLowerCase();
      return (q.isEmpty || name.contains(q)) && inLifePeriod(x['createdAt'] ?? x['created'], _period);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(_pageTitle(widget.type), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: LifePeriodPicker(value: _period, onChanged: (v) => setState(() => _period = v)),
            ),
            IconButton.filled(
              icon: const Icon(Icons.add),
              tooltip: I18n.t('add'),
              onPressed: () => _openForm(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(I18n.t('life_no_items'))
        else
          for (final x in items) _item(context, x),
      ],
    );
  }

  String _extraLine(Map<String, dynamic> x) {
    final ar = I18n.ar;
    switch (widget.type) {
      case 'tasks':
        final due = _numOf(x['dueAt']);
        final priority = _str(x['priority']);
        final dueText = due != 0 ? ' · ${lifeFullTime(due.toInt(), ar)}' : '';
        return '$priority $dueText'.trim();
      case 'habits':
        return '${I18n.t('life_streak')}: ${_fmtNum(_numOf(x['streak']))}';
      case 'goals':
        final kind = x['type'] == 'project' ? I18n.t('life_project') : I18n.t('life_goal');
        return '$kind · ${_fmtNum(_numOf(x['progress']))}%';
      case 'notes':
        final created = _numOf(x['created']);
        return created != 0 ? lifeFullTime(created.toInt(), ar) : '';
      default:
        return '';
    }
  }

  Widget _item(BuildContext context, Map<String, dynamic> x) {
    final type = widget.type;
    final done = x['done'] == true;
    final name = _str(x[_textKey(type)]);
    final recorded = _str(x['lifeAchievementId']).isNotEmpty;
    final extra = _extraLine(x);
    final scheme = Theme.of(context).colorScheme;
    final compact = _compact;
    return Card(
      margin: compact ? const EdgeInsets.symmetric(vertical: 3, horizontal: 4) : null,
      color: done ? scheme.primary.withValues(alpha: 0.07) : null,
      shape: done
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
            )
          : null,
      child: Padding(
        padding: compact ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9) : const EdgeInsets.all(4),
        child: Row(
          children: [
            if (type != 'notes')
              compact
                  ? Transform.scale(scale: 0.85, child: Checkbox(value: done, onChanged: (_) => _toggle(x)))
                  : Checkbox(value: done, onChanged: (_) => _toggle(x)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: TextStyle(fontWeight: done ? FontWeight.w700 : null)),
                    if (extra.isNotEmpty) Text(extra, style: const TextStyle(fontSize: 12)),
                    if (done)
                      Text(
                        '✓ ${I18n.t('life_done')}'
                        '${recorded ? ' · ${I18n.t('life_achievement_recorded')}' : ''}',
                        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
              ),
            ),
            if (type == 'goals' && !done)
              TextButton(onPressed: () => _inc(x), child: const Text('+10%')),
            if (done && type != 'notes' && !recorded)
              TextButton(onPressed: () => _achieve(x), child: Text(I18n.t('achievement'))),
            if (!done)
              IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _openForm(x)),
            IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(x)),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(Map<String, dynamic> x) async {
    final type = widget.type;
    if (type == 'notes') return;
    if (x['done'] == true) {
      x['done'] = false;
      if (type == 'tasks') x.remove('completedAt');
      if (type == 'habits') x['lastDone'] = null;
      _save();
      return;
    }
    // Web completeLife(): the completion dialog runs first; cancel leaves the item open.
    final badges = await runLifeCompletion(context, widget.app, _lifeType(type, x), x, () {
      x['done'] = true;
      if (type == 'tasks') x['completedAt'] = DateTime.now().millisecondsSinceEpoch;
      if (type == 'habits') _finishHabit(x);
      if (type == 'goals') x['progress'] = 100;
      return <AchBadge>[];
    });
    if (badges == null || !mounted) return;
    _save();
    for (final b in badges) {
      showToast(context, achievementNoticeText(b));
    }
  }

  /// Web +10% button: progress capped at 100; reaching 100 runs completeLife().
  Future<void> _inc(Map<String, dynamic> x) async {
    x['progress'] = min<num>(100, _numOf(x['progress']) + 10);
    if (x['progress'] == 100 && x['done'] != true) {
      final badges = await runLifeCompletion(context, widget.app, _lifeType('goals', x), x, () {
        x['done'] = true;
        return <AchBadge>[];
      });
      if (badges != null && mounted) {
        for (final b in badges) {
          showToast(context, achievementNoticeText(b));
        }
      }
    }
    if (mounted) _save();
  }

  Future<void> _achieve(Map<String, dynamic> x) async {
    await recordLifeAchievementNow(context, widget.app, _lifeType(widget.type, x), x);
    if (mounted) setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> x) async {
    final ok = await confirmDialog(context, I18n.t('delete'), I18n.t('deleteConfirm'));
    if (!ok || !mounted) return;
    (widget.app.db[widget.type] as List).removeWhere((v) => identical(v, x));
    _save();
  }

  Future<void> _openForm([Map<String, dynamic>? existing]) async {
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _LifeItemDialog(type: widget.type, existing: existing),
    );
    if (values == null || !mounted) return;
    final db = widget.app.db;
    final type = widget.type;
    final now = DateTime.now().millisecondsSinceEpoch;
    final x = existing ?? <String, dynamic>{};
    int keepCreated(Object? v) => _numOf(v) != 0 ? _numOf(v).toInt() : now;

    switch (type) {
      case 'tasks':
        x['title'] = values['text'];
        x['priority'] = values['priority'];
        x['dueAt'] = values['dueAt'];
        x['createdAt'] = keepCreated(x['createdAt']);
        x['created'] = keepCreated(x['created']);
        break;
      case 'habits':
        x['name'] = values['text'];
        x['created'] = keepCreated(x['created']);
        x['streak'] = _numOf(x['streak']);
        break;
      case 'notes':
        x['body'] = values['text'];
        x['created'] = keepCreated(x['created']);
        break;
      default:
        x['title'] = values['text'];
        x['type'] = values['goalType'];
        x['progress'] = _numOf(x['progress']);
        x['created'] = keepCreated(x['created']);
    }

    // Web: customization is kept, and description/category come from it.
    final cust = Map<String, dynamic>.from((x['customization'] as Map?) ?? <String, dynamic>{});
    x['customization'] = cust;
    x['description'] = _str(cust['description']);
    x['category'] = _str(cust['category']);
    if (type == 'habits') {
      final f = _str(cust['frequency']);
      x['frequency'] = f.isNotEmpty
          ? f
          : (_str(x['frequency']).isNotEmpty ? x['frequency'] : 'daily');
    }

    if (existing == null) {
      x['id'] = uid();
      if (type == 'tasks') x['done'] = false;
      if (type == 'habits') {
        x['done'] = false;
        x['lastDone'] = null;
      }
      if (db[type] is! List) db[type] = <dynamic>[];
      (db[type] as List).insert(0, x);
    }
    _save();
  }
}

/// Add / edit dialog. Holds the basic fields of the web form. Returns the values on Save;
/// the list page applies them. The web's advanced customisation section is not ported yet.
class _LifeItemDialog extends StatefulWidget {
  const _LifeItemDialog({required this.type, this.existing});
  final String type;
  final Map<String, dynamic>? existing;

  @override
  State<_LifeItemDialog> createState() => _LifeItemDialogState();
}

class _LifeItemDialogState extends State<_LifeItemDialog> {
  late final TextEditingController _text;
  String? _priority;
  DateTime? _date;
  TimeOfDay? _time;
  String _goalType = 'goal';

  @override
  void initState() {
    super.initState();
    final x = widget.existing ?? const <String, dynamic>{};
    _text = TextEditingController(text: _str(x[_textKey(widget.type)]));
    final p = x['priority'];
    _priority = p is String && priorityKeys.contains(p) ? p : null;
    final due = _numOf(x['dueAt']);
    if (widget.type == 'tasks' && due != 0) {
      _date = DateTime.fromMillisecondsSinceEpoch(due.toInt());
      _time = TimeOfDay.fromDateTime(_date!);
    }
    _goalType = x['type'] == 'project' ? 'project' : 'goal';
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _fieldLabel() {
    switch (widget.type) {
      case 'tasks':
        return I18n.t('life_task_title');
      case 'habits':
        return I18n.t('life_habit_name');
      case 'notes':
        return I18n.t('life_note_text');
      default:
        return I18n.t('life_name');
    }
  }

  /// Web: a required field that is empty keeps the modal open (no save, no message).
  void _submit() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    int? dueAt;
    if (widget.type == 'tasks' && _date != null) {
      final t = _time ?? const TimeOfDay(hour: 23, minute: 59);
      dueAt = DateTime(_date!.year, _date!.month, _date!.day, t.hour, t.minute).millisecondsSinceEpoch;
    }
    Navigator.pop(context, {
      'text': text,
      'priority': _priority,
      'dueAt': dueAt,
      'goalType': _goalType,
    });
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? I18n.t('life_edit_title') : I18n.t('life_add_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _text,
              autofocus: !isEdit,
              minLines: type == 'notes' ? 5 : 1,
              maxLines: type == 'notes' ? 5 : 1,
              decoration: InputDecoration(labelText: _fieldLabel(), border: const OutlineInputBorder()),
            ),
            if (type == 'tasks') ...[
              const SizedBox(height: 12),
              InputDecorator(
                decoration: InputDecoration(labelText: I18n.t('life_priority'), border: const OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _priority,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('—')),
                      for (final k in priorityKeys)
                        DropdownMenuItem<String?>(value: k, child: Text(I18n.t('priority_$k'))),
                    ],
                    onChanged: (v) => setState(() => _priority = v),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event),
                      label: Text(_date == null
                          ? I18n.t('life_due_date')
                          : '${_two(_date!.day)}/${_two(_date!.month)}/${_date!.year}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date ?? DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => _date = picked);
                      },
                    ),
                  ),
                  if (_date != null)
                    IconButton(
                      tooltip: I18n.t('life_clear'),
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _date = null),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: Text(_time == null ? I18n.t('life_due_time') : _time!.format(context)),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _time ?? const TimeOfDay(hour: 23, minute: 59),
                        );
                        if (picked != null) setState(() => _time = picked);
                      },
                    ),
                  ),
                ],
              ),
            ],
            if (type == 'goals') ...[
              const SizedBox(height: 12),
              InputDecorator(
                decoration: InputDecoration(labelText: I18n.t('life_type'), border: const OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _goalType,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(value: 'goal', child: Text(I18n.t('life_goal'))),
                      DropdownMenuItem(value: 'project', child: Text(I18n.t('life_project'))),
                    ],
                    onChanged: (v) => setState(() => _goalType = v ?? 'goal'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(I18n.t('cancel'))),
        FilledButton(onPressed: _submit, child: Text(I18n.t('save'))),
      ],
    );
  }
}
