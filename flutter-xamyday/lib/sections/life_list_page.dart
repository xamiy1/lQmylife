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
import '../core/appearance.dart';
import '../core/ui_kit.dart';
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

  /// Web body.tasks-grid: the item lists show two columns.
  bool get _grid {
    final p = widget.app.db['preferences'];
    return p is Map && p['taskView'] == 'grid';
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
    final colors = titleColors(widget.app.db);
    final doneCount = items.where((x) => x['done'] == true).length;
    return ResponsiveBody(
      child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        GradientHeader(
          title: _pageTitle(widget.type),
          subtitle: '${items.length} · $doneCount ✓',
          icon: _headerIcon(widget.type),
          colors: colors,
        ),
        const SizedBox(height: 14),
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
        else if (_grid)
          _gridRows(context, items)
        else
          for (final (i, x) in items.indexed) SlideFadeIn(index: i, child: _item(context, x)),
      ],
      ),
    );
  }

  static IconData _headerIcon(String type) {
    switch (type) {
      case 'habits':
        return Icons.repeat_rounded;
      case 'notes':
        return Icons.sticky_note_2_outlined;
      case 'goals':
        return Icons.flag_rounded;
      default:
        return Icons.check_circle_outline_rounded;
    }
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

  /// Two items per row (web grid), each item as a card with its actions under the text.
  Widget _gridRows(BuildContext context, List<Map<String, dynamic>> items) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _gridItem(context, items[i])),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < items.length ? _gridItem(context, items[i + 1]) : const SizedBox()),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _gridItem(BuildContext context, Map<String, dynamic> x) {
    final type = widget.type;
    final done = x['done'] == true;
    final name = _str(x[_textKey(type)]);
    final recorded = _str(x['lifeAchievementId']).isNotEmpty;
    final extra = _extraLine(x);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: done ? scheme.primary.withValues(alpha: 0.07) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (type != 'notes') Checkbox(value: done, onChanged: (_) => _toggle(x)),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _delete(x),
                ),
              ],
            ),
            Text(name, style: TextStyle(fontWeight: done ? FontWeight.w700 : null)),
            if (extra.isNotEmpty) Text(extra, style: const TextStyle(fontSize: 12)),
            if (done)
              Text(
                '✓ ${I18n.t('life_done')}'
                '${recorded ? ' · ${I18n.t('life_achievement_recorded')}' : ''}',
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
              ),
            Wrap(
              spacing: 4,
              children: [
                if (type == 'goals' && !done) TextButton(onPressed: () => _inc(x), child: const Text('+10%')),
                if (done && type != 'notes' && !recorded)
                  TextButton(onPressed: () => _achieve(x), child: Text(I18n.t('achievement'))),
                if (!done)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _openForm(x),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.primary.withValues(alpha: done ? 0.3 : 0.12)),
      ),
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
                    if (type == 'goals') ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: (_numOf(x['progress']) / 100).clamp(0, 1).toDouble()),
                          duration: Motion.slow,
                          curve: Motion.curve,
                          builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 6),
                        ),
                      ),
                    ],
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
    final cust = Map<String, dynamic>.from((values['customization'] as Map?) ?? <String, dynamic>{});
    x['customization'] = cust;
    x['description'] = _str(cust['description']);
    x['category'] = _str(cust['category']);
    // Web renderList save: type-specific values copied from the customisation.
    if (type == 'tasks') {
      if (_str(cust['duration']).isNotEmpty) x['duration'] = max<num>(1, _numOf(cust['duration']));
      if (_str(cust['repeat']).isNotEmpty) x['repeat'] = cust['repeat'];
    }
    if (type == 'habits') {
      final f = _str(cust['frequency']);
      x['frequency'] = f.isNotEmpty
          ? f
          : (_str(x['frequency']).isNotEmpty ? x['frequency'] : 'daily');
      if (_str(cust['weeklyTarget']).isNotEmpty) x['weeklyTarget'] = _numOf(cust['weeklyTarget']);
    }
    if (type == 'goals' && _str(cust['targetDate']).isNotEmpty) x['targetDate'] = cust['targetDate'];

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

/// One field of the web's advanced customisation (life-app/index.html renderList addForm).
class _Fld {
  const _Fld(this.key, this.kind, this.ar, this.en, {this.lines = 1, this.opts = const []});
  final String key;

  /// text | num | url | date | time | area (multi-line) | select
  final String kind;
  final String ar;
  final String en;
  final int lines;

  /// select options: [value, ar label, en label].
  final List<List<String>> opts;

  String get label => I18n.ar ? ar : en;
}

const _commonFields = <_Fld>[
  _Fld('category', 'text', 'التصنيف', 'Category'),
  _Fld('tags', 'text', 'وسوم مفصولة بفواصل', 'Tags (comma separated)'),
  _Fld('area', 'select', 'مجال الحياة', 'Life area', opts: [
    ['personal', 'شخصي', 'Personal'],
    ['work', 'عمل', 'Work'],
    ['study', 'دراسة', 'Study'],
    ['health', 'صحة', 'Health'],
    ['family', 'عائلة', 'Family'],
    ['other', 'أخرى', 'Other'],
  ]),
  _Fld('importance', 'select', 'الأهمية', 'Importance', opts: [
    ['low', 'منخفضة', 'Low'],
    ['medium', 'متوسطة', 'Medium'],
    ['high', 'عالية', 'High'],
    ['critical', 'حرجة', 'Critical'],
  ]),
  _Fld('energy', 'select', 'مستوى الطاقة المطلوب', 'Required energy', opts: [
    ['low', 'منخفض', 'Low'],
    ['medium', 'متوسط', 'Medium'],
    ['high', 'مرتفع', 'High'],
  ]),
  _Fld('context', 'select', 'سياق التنفيذ', 'Context', opts: [
    ['home', 'المنزل', 'Home'],
    ['office', 'العمل', 'Office'],
    ['outside', 'خارج المنزل', 'Outside'],
    ['computer', 'على الحاسوب', 'Computer'],
    ['phone', 'على الهاتف', 'Phone'],
    ['anywhere', 'أي مكان', 'Anywhere'],
  ]),
  _Fld('startDate', 'date', 'تاريخ البدء', 'Start date'),
  _Fld('endDate', 'date', 'تاريخ الانتهاء المستهدف', 'Target date'),
  _Fld('reminder', 'text', 'موعد التذكير', 'Reminder'),
  _Fld('location', 'text', 'المكان', 'Location'),
  _Fld('estimatedCost', 'num', 'التكلفة التقديرية', 'Estimated cost'),
  _Fld('referenceUrl', 'url', 'رابط مرجعي', 'Reference URL'),
  _Fld('color', 'text', 'لون مخصص (اسم أو HEX)', 'Custom colour'),
  _Fld('icon', 'text', 'رمز مخصص (Emoji)', 'Custom icon'),
  _Fld('description', 'area', 'وصف تفصيلي', 'Detailed description', lines: 4),
  _Fld('notes', 'area', 'ملاحظات إضافية', 'Additional notes', lines: 3),
  _Fld('successCriteria', 'area', 'معايير النجاح', 'Success criteria', lines: 3),
  _Fld('resources', 'area', 'الموارد المطلوبة', 'Required resources', lines: 3),
];

List<_Fld> _specificFields(String type) {
  switch (type) {
    case 'tasks':
      return const [
        _Fld('duration', 'num', 'المدة المتوقعة بالدقائق', 'Estimated duration (minutes)'),
        _Fld('bufferMinutes', 'num', 'وقت احتياطي بالدقائق', 'Buffer time (minutes)'),
        _Fld('repeat', 'select', 'التكرار', 'Repeat', opts: [
          ['none', 'بدون تكرار', 'No repeat'],
          ['daily', 'يومياً', 'Daily'],
          ['weekdays', 'أيام العمل', 'Weekdays'],
          ['weekly', 'أسبوعياً', 'Weekly'],
          ['monthly', 'شهرياً', 'Monthly'],
          ['yearly', 'سنوياً', 'Yearly'],
        ]),
        _Fld('taskStatus', 'select', 'الحالة الأولية', 'Initial status', opts: [
          ['not-started', 'لم تبدأ', 'Not started'],
          ['in-progress', 'قيد التنفيذ', 'In progress'],
          ['waiting', 'بانتظار شيء', 'Waiting'],
          ['delegated', 'مفوّضة', 'Delegated'],
        ]),
        _Fld('estimatedEffort', 'select', 'الجهد', 'Effort', opts: [
          ['small', 'بسيط', 'Small'],
          ['medium', 'متوسط', 'Medium'],
          ['large', 'كبير', 'Large'],
        ]),
        _Fld('timeBlock', 'text', 'الفترة المفضلة', 'Preferred time'),
        _Fld('checklist', 'area', 'قائمة خطوات فرعية (كل خطوة في سطر)', 'Subtask checklist (one per line)', lines: 5),
        _Fld('dependencies', 'area', 'المهام أو المتطلبات السابقة', 'Dependencies', lines: 3),
        _Fld('delegatedTo', 'area', 'الشخص المسؤول أو المفوّض إليه', 'Assigned/delegated person', lines: 2),
      ];
    case 'habits':
      return const [
        _Fld('frequency', 'select', 'التكرار', 'Frequency', opts: [
          ['daily', 'يومياً', 'Daily'],
          ['weekdays', 'أيام العمل', 'Weekdays'],
          ['weekly', 'أسبوعياً', 'Weekly'],
          ['weekends', 'عطلة نهاية الأسبوع', 'Weekends'],
          ['custom', 'مخصص', 'Custom'],
        ]),
        _Fld('weeklyTarget', 'num', 'عدد مرات التنفيذ أسبوعياً', 'Times per week'),
        _Fld('habitTime', 'time', 'الوقت المفضل', 'Preferred time'),
        _Fld('minimumTarget', 'text', 'الحد الأدنى اليومي', 'Minimum daily target'),
        _Fld('targetValue', 'num', 'القيمة المستهدفة', 'Target value'),
        _Fld('unit', 'text', 'وحدة القياس', 'Tracking unit'),
        _Fld('difficulty', 'select', 'مستوى الصعوبة', 'Difficulty', opts: [
          ['easy', 'سهل', 'Easy'],
          ['medium', 'متوسط', 'Medium'],
          ['hard', 'صعب', 'Hard'],
        ]),
        _Fld('tracking', 'select', 'طريقة التتبع', 'Tracking method', opts: [
          ['boolean', 'تم / لم يتم', 'Done / not done'],
          ['quantity', 'كمية أو عدد', 'Quantity'],
          ['duration', 'مدة زمنية', 'Duration'],
        ]),
        _Fld('habitStartDate', 'date', 'تاريخ بدء العادة', 'Habit start date'),
        _Fld('habitEndDate', 'date', 'تاريخ المراجعة', 'Review date'),
        _Fld('trigger', 'area', 'المحفّز أو الإشارة التي تذكّرك بالعادة', 'Trigger/cue', lines: 2),
        _Fld('routine', 'area', 'خطوات تنفيذ العادة', 'Routine steps', lines: 3),
        _Fld('reward', 'area', 'المكافأة بعد الالتزام', 'Reward for consistency', lines: 2),
        _Fld('obstacles', 'area', 'العوائق المتوقعة وخطة التعامل معها', 'Expected obstacles and response plan', lines: 3),
      ];
    case 'goals':
      return const [
        _Fld('goalHorizon', 'select', 'الأفق الزمني', 'Time horizon', opts: [
          ['short', 'قصير المدى', 'Short term'],
          ['medium', 'متوسط المدى', 'Medium term'],
          ['long', 'طويل المدى', 'Long term'],
        ]),
        _Fld('targetDate', 'date', 'التاريخ المستهدف', 'Target date'),
        _Fld('startDateGoal', 'date', 'تاريخ البدء', 'Start date'),
        _Fld('metric', 'text', 'مؤشر قياس التقدم', 'Progress metric'),
        _Fld('targetValue', 'num', 'القيمة النهائية المستهدفة', 'Target value'),
        _Fld('currentValue', 'num', 'القيمة الحالية', 'Current value'),
        _Fld('unit', 'text', 'وحدة القياس', 'Unit'),
        _Fld('team', 'text', 'الفريق أو المشاركون', 'Team / collaborators'),
        _Fld('reviewDate', 'date', 'موعد المراجعة الدورية', 'Review date'),
        _Fld('milestoneDate', 'date', 'موعد المرحلة القادمة', 'Next milestone date'),
        _Fld('milestones', 'area', 'المراحل الرئيسية (كل مرحلة في سطر)', 'Milestones (one per line)', lines: 5),
        _Fld('nextActions', 'area', 'الخطوات التالية', 'Next actions', lines: 3),
        _Fld('risks', 'area', 'المخاطر والعوائق المحتملة', 'Risks and blockers', lines: 3),
        _Fld('successCriteria', 'area', 'كيف ستعرف أن الهدف تحقق؟', 'How will success be measured?', lines: 3),
        _Fld('stakeholders', 'area', 'الأطراف المعنية', 'Stakeholders', lines: 2),
      ];
    default:
      return const [];
  }
}

/// Add / edit dialog: the web modal. Basic fields, then the collapsible advanced customisation.
/// Returns the values on Save; the list page applies them.
class _LifeItemDialog extends StatefulWidget {
  const _LifeItemDialog({required this.type, this.existing});
  final String type;
  final Map<String, dynamic>? existing;

  @override
  State<_LifeItemDialog> createState() => _LifeItemDialogState();
}

/// Icon for each list type (used in the add/edit dialog header).
IconData _typeIcon(String type) {
  switch (type) {
    case 'habits':
      return Icons.repeat_rounded;
    case 'notes':
      return Icons.sticky_note_2_outlined;
    case 'goals':
      return Icons.flag_rounded;
    default:
      return Icons.check_circle_outline_rounded;
  }
}

class _LifeItemDialogState extends State<_LifeItemDialog> {
  late final TextEditingController _text;
  String? _priority;
  DateTime? _date;
  TimeOfDay? _time;
  String _goalType = 'goal';

  /// Shared controllers and values per customisation key (the web reads each key from the modal).
  final Map<String, TextEditingController> _ctl = {};
  final Map<String, String> _vals = {};

  List<_Fld> get _common => _commonFields;
  List<_Fld> get _specific => _specificFields(widget.type);

  /// Each input has its own slot. The web reads the same key from two inputs in goals (common and
  /// type-specific); on save the later input wins, which is what the loop in _submit reproduces.
  String _slot(String group, _Fld f) => '$group:${f.key}';

  String _valueOf(_Fld f, String group) => f.kind == 'date' || f.kind == 'time' || f.kind == 'select'
      ? (_vals[_slot(group, f)] ?? '')
      : (_ctl[_slot(group, f)]?.text ?? '');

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

    // Web prefill: customisation first, then the legacy top-level field of the same name.
    final cust = (x['customization'] as Map?) ?? const {};
    final legacy = <String, Object?>{
      'category': x['category'],
      'description': x['description'],
      'notes': x['notes'],
      'duration': x['duration'],
      'frequency': x['frequency'],
      'targetDate': x['targetDate'],
    };
    for (final group in const ['c', 's']) {
      for (final f in group == 'c' ? _common : _specific) {
        final v = cust[f.key] ?? legacy[f.key];
        final text = v == null ? '' : v.toString();
        if (f.kind == 'date' || f.kind == 'time' || f.kind == 'select') {
          _vals[_slot(group, f)] = text;
        } else {
          _ctl[_slot(group, f)] = TextEditingController(text: text);
        }
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    for (final c in _ctl.values) {
      c.dispose();
    }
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
    // Web: customisation keeps its other keys; each field in the form is set, or removed when empty.
    final cust = Map<String, dynamic>.from((widget.existing?['customization'] as Map?) ?? <String, dynamic>{});
    for (final group in const ['c', 's']) {
      for (final f in group == 'c' ? _common : _specific) {
        final v = _valueOf(f, group).trim();
        if (v.isEmpty) {
          cust.remove(f.key);
        } else {
          cust[f.key] = v;
        }
      }
    }
    Navigator.pop(context, {
      'text': text,
      'priority': _priority,
      'dueAt': dueAt,
      'goalType': _goalType,
      'customization': cust,
    });
  }

  Future<void> _pickDate(_Fld f, String g) async {
    final cur = DateTime.tryParse(_vals[_slot(g, f)] ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: cur ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _vals[_slot(g, f)] = '${picked.year}-${_two(picked.month)}-${_two(picked.day)}');
    }
  }

  Future<void> _pickTime(_Fld f, String g) async {
    final parts = (_vals[_slot(g, f)] ?? '').split(':');
    final initial = parts.length == 2 && int.tryParse(parts[0]) != null && int.tryParse(parts[1]) != null
        ? TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]))
        : const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() => _vals[_slot(g, f)] = '${_two(picked.hour)}:${_two(picked.minute)}');
    }
  }

  Widget _advField(_Fld f, String g) {
    switch (f.kind) {
      case 'select':
        return InputDecorator(
          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              // A stored value outside the options (legacy data) shows as "Not set" instead of failing.
              value: f.opts.any((o) => o[0] == (_vals[_slot(g, f)] ?? '')) ? _vals[_slot(g, f)] : '',
              isExpanded: true,
              items: [
                DropdownMenuItem(value: '', child: Text(I18n.ar ? 'بدون تحديد' : 'Not set')),
                for (final o in f.opts) DropdownMenuItem(value: o[0], child: Text(I18n.ar ? o[1] : o[2])),
              ],
              onChanged: (v) => setState(() => _vals[_slot(g, f)] = v ?? ''),
            ),
          ),
        );
      case 'date':
      case 'time':
        final v = _vals[_slot(g, f)] ?? '';
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: Icon(f.kind == 'date' ? Icons.event : Icons.schedule),
                label: Text(v.isEmpty ? f.label : v),
                onPressed: () => f.kind == 'date' ? _pickDate(f, g) : _pickTime(f, g),
              ),
            ),
            if (v.isNotEmpty)
              IconButton(
                tooltip: I18n.t('life_clear'),
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() => _vals[_slot(g, f)] = ''),
              ),
          ],
        );
      case 'area':
        return TextField(
          controller: _ctl[_slot(g, f)],
          minLines: f.lines,
          maxLines: f.lines,
          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
        );
      case 'num':
        return TextField(
          controller: _ctl[_slot(g, f)],
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
        );
      case 'url':
        return TextField(
          controller: _ctl[_slot(g, f)],
          keyboardType: TextInputType.url,
          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
        );
      default:
        return TextField(
          controller: _ctl[_slot(g, f)],
          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
        );
    }
  }

  Widget _gap(Widget child) => Padding(padding: const EdgeInsets.only(top: 10), child: child);

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final isEdit = widget.existing != null;
    final ar = I18n.ar;
    return AlertDialog(
      icon: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.secondary]),
        ),
        child: Icon(_typeIcon(type), color: Colors.white),
      ),
      title: Text(isEdit ? I18n.t('life_edit_title') : I18n.t('life_add_title'), textAlign: TextAlign.center),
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
              decoration: InputDecoration(labelText: _fieldLabel(), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
            ),
            if (type == 'tasks') ...[
              const SizedBox(height: 12),
              InputDecorator(
                decoration: InputDecoration(labelText: I18n.t('life_priority'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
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
                          : formatDateOnly(_date!)),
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
                decoration: InputDecoration(labelText: I18n.t('life_type'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(18)))),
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
            _gap(
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(ar ? 'فتح التخصيص المتقدم' : 'Open advanced customisation'),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                children: [
                  Text(
                    ar
                        ? 'خصص العنصر بالتفصيل. جميع الحقول اختيارية، ويمكنك ترك ما لا تحتاجه فارغاً.'
                        : 'Configure this item in detail. All fields are optional; leave anything you do not need blank.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(ar ? 'الإعدادات العامة' : 'General settings',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  for (final f in _common) _gap(_advField(f, 'c')),
                  const SizedBox(height: 10),
                  Text(ar ? 'تخصيص حسب نوع العنصر' : 'Type-specific settings',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  for (final f in _specific) _gap(_advField(f, 's')),
                ],
              ),
            ),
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

/// Quick add from the app bar menu: the Life list form for one type, shown as a dialog on the current page.
Future<void> quickAddItem(BuildContext context, AppState app, String type) async {
  final values = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _LifeItemDialog(type: type),
  );
  if (values == null) return;
  final now = DateTime.now().millisecondsSinceEpoch;
  final cust = Map<String, dynamic>.from((values['customization'] as Map?) ?? <String, dynamic>{});
  final x = <String, dynamic>{
    'id': uid(),
    'created': now,
    'customization': cust,
    'description': _str(cust['description']),
    'category': _str(cust['category']),
  };
  switch (type) {
    case 'tasks':
      x['title'] = values['text'];
      x['priority'] = values['priority'];
      x['dueAt'] = values['dueAt'];
      x['createdAt'] = now;
      x['done'] = false;
      if (_str(cust['duration']).isNotEmpty) x['duration'] = max<num>(1, _numOf(cust['duration']));
      if (_str(cust['repeat']).isNotEmpty) x['repeat'] = cust['repeat'];
      break;
    case 'habits':
      x['name'] = values['text'];
      x['done'] = false;
      x['lastDone'] = null;
      x['streak'] = 0;
      final f = _str(cust['frequency']);
      x['frequency'] = f.isNotEmpty ? f : 'daily';
      if (_str(cust['weeklyTarget']).isNotEmpty) x['weeklyTarget'] = _numOf(cust['weeklyTarget']);
      break;
    case 'notes':
      x['body'] = values['text'];
      break;
    default:
      x['title'] = values['text'];
      x['type'] = values['goalType'];
      x['progress'] = 0;
      if (_str(cust['targetDate']).isNotEmpty) x['targetDate'] = cust['targetDate'];
  }
  if (app.db[type] is! List) app.db[type] = <dynamic>[];
  (app.db[type] as List).insert(0, x);
  app.save();
}
