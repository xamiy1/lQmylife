import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/fit_data.dart';
import '../core/fitlife_week.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// FitLife Pro (web routes['health-fitlife']): plans, today's checklist, progress.
/// Opened from the Exercises page (web health-exercise), so it is not in the drawer.
class FitLifePage extends StatefulWidget {
  const FitLifePage({super.key, required this.app, this.initialTab = 'myPlans'});
  final AppState app;
  // 'myPlans', 'today' or 'progress' (web fitlifeTab)
  final String initialTab;
  @override
  State<FitLifePage> createState() => _FitLifePageState();
}

class _FitLifePageState extends State<FitLifePage> {
  late String _tab = widget.initialTab;

  // Web checkPlanWeek(): after a tick, if the plan's week is complete, ask how to record it.
  Future<void> _checkWeek(Map<String, dynamic> plan) async {
    final wk = completedPlanWeek(widget.app.db, plan, DateTime.now());
    if (wk == null || !mounted) return;
    final achievement = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var choice = true; // web: achievement selected by default
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(tr('اكتملت الخطة الأسبوعية', 'Weekly plan completed')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(tr('أكملت جميع أيام التدريب المحددة.', 'You completed all scheduled training days.')),
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  value: true,
                  groupValue: choice,
                  title: Text(tr('إنجاز · 100 نقطة', 'Achievement · 100 points')),
                  onChanged: (v) => setLocal(() => choice = v ?? true),
                ),
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  value: false,
                  groupValue: choice,
                  title: Text(tr('عادي · 70 نقطة', 'Normal · 70 points')),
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
    if (achievement == null || !mounted) return;
    await recordPlanWeek(widget.app, plan, wk, achievement, tr('أسبوع مكتمل', 'Week completed'));
    if (!mounted) return;
    setState(() {});
    showToast(context, tr('تم تسجيل الأسبوع المكتمل', 'Completed week recorded'));
  }

  List<Map<String, dynamic>> get _plans {
    final f = fitOf(widget.app.db);
    return (f['plans'] as List).whereType<Map<String, dynamic>>().toList();
  }

  Future<void> _openEditor(Map<String, dynamic>? plan) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanEditorPage(app: widget.app, initial: plan)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${tr('اللياقة', 'FitLife')} Pro', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'myPlans', label: Text(tr('خطط', 'Plans'))),
            ButtonSegment(value: 'today', label: Text(tr('اليوم', 'Today'))),
            ButtonSegment(value: 'progress', label: Text(tr('التقدم', 'Progress'))),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        const SizedBox(height: 12),
        if (_tab == 'myPlans') _plansTab(context),
        if (_tab == 'today') _today(context),
        if (_tab == 'progress') _progress(context),
      ],
    );
  }

  Widget _plansTab(BuildContext context) {
    final plans = _plans;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Text(tr('إجمالي خططك', 'Total plans'), style: Theme.of(context).textTheme.bodyMedium),
            Text('${plans.length}', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(onPressed: () => _openEditor(null), child: Text(tr('➕ إنشاء خطة أسبوعية جديدة', '➕ Create new weekly plan'))),
      const SizedBox(height: 12),
      if (plans.isEmpty) EmptyState(tr('لا خطط بعد.', 'No plans yet.')),
      for (final p in plans) _planCard(context, p),
    ]);
  }

  Widget _planCard(BuildContext context, Map<String, dynamic> p) {
    final active = p['active'] == true;
    final startMs = ((p['startDate'] ?? p['created']) as num).toInt();
    final start = fitShortDate(startMs);
    final end = fitShortDate(p['endDate'] is num ? (p['endDate'] as num).toInt() : startMs + 7 * 24 * 3600 * 1000);
    final days = fitDayKeys.where((d) => fitDayList(p, d).isNotEmpty).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
            Text(active ? tr('نشطة', 'Active') : tr('متوقفة', 'Paused'),
                style: TextStyle(color: active ? Colors.green : Colors.grey, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          Text('${fitExerciseTotal(p)} ${tr('تمارين', 'Exercises')} •  $days'),
          Text('$start → $end'),
          const SizedBox(height: 8),
          Row(children: [
            OutlinedButton(
              onPressed: () => _setActive(p, !active),
              child: Text(active ? tr('إيقاف', 'Stop') : tr('▶ تفعيل', '▶ Activate')),
            ),
            const SizedBox(width: 6),
            OutlinedButton(onPressed: () => _openEditor(p), child: const Text('✏')),
            const Spacer(),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
          ]),
        ]),
      ),
    );
  }

  // Web toggle: flips `active` only; the plan's startDate is not changed.
  void _setActive(Map<String, dynamic> p, bool v) {
    p['active'] = v;
    widget.app.save();
    setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final ok = await confirmDialog(context, tr('حذف', 'Delete'), '${tr('حذف', 'Delete')} "${p['name']}"?');
    if (!ok) return;
    (fitOf(widget.app.db)['plans'] as List).removeWhere((x) => x is Map && x['id'] == p['id']);
    widget.app.save();
    setState(() {});
  }

  Widget _today(BuildContext context) {
    final f = fitOf(widget.app.db);
    final day = fitDayKeys[DateTime.now().weekday % 7];
    final date = todayKey();
    final done = f['todayDone'] as Map;
    final items = <Widget>[];
    for (final p in _plans.where((p) => p['active'] == true)) {
      final list = fitDayList(p, day);
      for (var i = 0; i < list.length; i++) {
        final ex = list[i];
        final key = '${p['id']}_${date}_${day}_$i';
        final isDone = done[key] == true;
        items.add(Card(
          child: ListTile(
            leading: Icon(isDone ? Icons.check_circle : Icons.radio_button_unchecked),
            title: Text(ex['name'].toString(), style: TextStyle(decoration: isDone ? TextDecoration.lineThrough : null)),
            subtitle: Text('${p['name']} · ${fitOr(ex['sets'], 3)} ${tr('جولات', 'sets')} × ${fitOr(ex['reps'], 10)}'),
            onTap: () {
              done[key] = !isDone;
              widget.app.save();
              setState(() {});
              _checkWeek(p);
            },
          ),
        ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('تمارين اليوم', 'Today’s exercises'), style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(
        tr(
          'يمكن تسجيل التمرين في يومه فقط؛ لا يمكن تحديد أيام مستقبلية كمكتملة.',
          'Exercises can only be marked on their scheduled date. Future days cannot be completed in advance.',
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      if (items.isEmpty) EmptyState(tr('لا توجد تمارين مجدولة اليوم', 'No exercises scheduled today')),
      ...items,
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => setState(() => _tab = 'myPlans'), child: Text(tr('الخطط', 'Plans'))),
    ]);
  }

  // Web: Math.min(100, Math.round(done/total*100)), 0 when total is 0.
  int _percent(int done, int total) {
    if (total <= 0) return 0;
    final v = (done / total * 100).round();
    return v > 100 ? 100 : v;
  }

  // Web renderProgress: overall percent, then each plan's done/total over all recorded checks.
  Widget _progress(BuildContext context) {
    final f = fitOf(widget.app.db);
    final todayDone = f['todayDone'] as Map;
    final plans = _plans;
    final stats = <({Map<String, dynamic> plan, int total, int done, int pct})>[];
    for (final p in plans) {
      final total = fitExerciseTotal(p);
      var done = 0;
      for (final e in todayDone.entries) {
        if (e.key.toString().startsWith('${p['id']}_') && e.value == true) done++;
      }
      final pct = _percent(done, total);
      stats.add((plan: p, total: total, done: done, pct: pct));
    }
    final grandTotal = stats.fold<int>(0, (s, x) => s + x.total);
    final grandDone = stats.fold<int>(0, (s, x) => s + x.done);
    final grandPct = _percent(grandDone, grandTotal);
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(tr('التقدم الإجمالي', 'Overall progress'), style: theme.textTheme.bodyMedium),
            Text('$grandPct%', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: theme.colorScheme.primary)),
            Text('$grandDone ${tr('من', 'of')} $grandTotal', style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
      if (stats.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(tr('لا خطط بعد.', 'No plans yet.'))))),
      for (final s in stats)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(s.plan['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                Text('${s.pct}%', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: s.pct / 100),
            ]),
          ),
        ),
    ]);
  }
}

/// Plan editor (web openPlanEditor). Edits a draft: Cancel discards it, Save stores it.
/// [initial] is an existing plan, a template copy, or null for a new plan.
class PlanEditorPage extends StatefulWidget {
  const PlanEditorPage({super.key, required this.app, this.initial});
  final AppState app;
  final Map<String, dynamic>? initial;
  @override
  State<PlanEditorPage> createState() => _PlanEditorPageState();
}

// Web DAYS_ICONS: saturday moon, sunday sun, other days calendar.
IconData _dayIcon(String d) => d == 'saturday' ? Icons.nightlight_round : (d == 'sunday' ? Icons.wb_sunny : Icons.calendar_today);

class _PlanEditorPageState extends State<PlanEditorPage> {
  late final Map<String, dynamic> _draft;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _sets = TextEditingController();
  final TextEditingController _reps = TextEditingController();
  final TextEditingController _rest = TextEditingController();
  String _day = 'saturday'; // web: fitlifeSelectedDay
  String _cat = 'chest'; // web: planEditorCat
  String? _exercise;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (widget.initial != null) {
      _draft = fitCopy(widget.initial!);
    } else {
      _draft = {
        'id': uid(),
        'name': '',
        'active': true,
        'days': {for (final d in fitDayKeys) d: <dynamic>[]},
        'startDate': now,
        'created': now,
      };
    }
    final days = _draft['days'] is Map ? _draft['days'] as Map : <dynamic, dynamic>{};
    for (final d in fitDayKeys) {
      if (days[d] is! List) days[d] = <dynamic>[];
    }
    _draft['days'] = days;
    _name.text = _draft['name']?.toString() ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _sets.dispose();
    _reps.dispose();
    _rest.dispose();
    super.dispose();
  }

  List _dayList(String day) => (_draft['days'] as Map)[day] as List;

  void _addExercise() {
    final names = exercisesByCat(_cat).map((e) => e.name).toList();
    final name = _exercise ?? (names.isEmpty ? null : names.first);
    if (name == null) return;
    setState(() {
      _dayList(_day).add({
        'name': name,
        'sets': _sets.text.trim(),
        'reps': _reps.text.trim(),
        'rest': _rest.text.trim(),
        'done': false,
      });
      _sets.clear();
      _reps.clear();
      _rest.clear();
      _exercise = null;
    });
    showToast(context, tr('تمت الإضافة', 'Added'));
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, tr('اكتب اسم الخطة', 'Enter plan name'));
      return;
    }
    _draft['name'] = name;
    var total = 0;
    for (final d in fitDayKeys) {
      total += _dayList(d).length;
    }
    if (total == 0) {
      showToast(context, tr('أضف تمريناً على الأقل', 'Add at least one exercise'));
      return;
    }
    // Web: endDate = start + 7 days (same time of day).
    final startMs = (_draft['startDate'] is num) ? (_draft['startDate'] as num).toInt() : DateTime.now().millisecondsSinceEpoch;
    final s = DateTime.fromMillisecondsSinceEpoch(startMs);
    final end = DateTime(s.year, s.month, s.day + 7, s.hour, s.minute, s.second, s.millisecond);
    _draft['endDate'] = end.millisecondsSinceEpoch;
    _draft['updated'] = DateTime.now().millisecondsSinceEpoch;

    final plans = fitOf(widget.app.db)['plans'] as List;
    final idx = plans.indexWhere((p) => p is Map && p['id'] == _draft['id']);
    if (idx >= 0) {
      plans[idx] = _draft;
    } else {
      plans.insert(0, _draft);
    }
    widget.app.save();
    showToast(context, tr('تم حفظ الخطة', 'Plan saved'));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final theme = Theme.of(context);
    final names = exercisesByCat(_cat).map((e) => e.name).toList();
    final selectedName = (_exercise != null && names.contains(_exercise)) ? _exercise : (names.isEmpty ? null : names.first);
    final list = _dayList(_day);
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? tr('✏ تعديل الخطة', '✏ Edit plan') : tr('➕ خطة أسبوعية جديدة', '➕ New weekly plan')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: tr('اسم الخطة', 'Plan name'), hintText: '...'),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in fitDayGridKeys)
              ChoiceChip(
                avatar: Icon(_dayIcon(d), size: 16),
                label: Text('${fitDayName(d)} · ${_dayList(d).length}'),
                selected: _day == d,
                onSelected: (_) => setState(() {
                  _day = d;
                  _exercise = null;
                }),
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Icon(_dayIcon(_day), size: 18),
            const SizedBox(width: 6),
            Text(fitDayName(_day), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in fitCategories())
              ChoiceChip(
                label: Text(c.label),
                selected: _cat == c.id,
                onSelected: (_) => setState(() {
                  _cat = c.id;
                  _exercise = null;
                }),
              ),
          ]),
          const SizedBox(height: 10),
          if (selectedName != null)
            DropdownButtonFormField<String>(
              value: selectedName,
              isExpanded: true,
              items: [for (final n in names) DropdownMenuItem(value: n, child: Text(n))],
              onChanged: (v) => setState(() => _exercise = v),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _sets, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('مجموعات', 'Sets')))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _reps, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('تكرار', 'Reps')))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _rest, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('راحة', 'Rest')))),
          ]),
          const SizedBox(height: 8),
          FilledButton(onPressed: selectedName == null ? null : _addExercise, child: Text(tr('إضافة', 'Add'))),
          const SizedBox(height: 8),
          for (var i = 0; i < list.length; i++)
            ListTile(
              dense: true,
              title: Text(list[i]['name'].toString()),
              subtitle: Text([
                if (list[i]['sets'].toString().isNotEmpty) '${list[i]['sets']} ${tr('مجموعات', 'Sets')}',
                if (list[i]['reps'].toString().isNotEmpty) '${list[i]['reps']} ${tr('تكرار', 'Reps')}',
              ].join(' • ')),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => list.removeAt(i)),
              ),
            ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(I18n.t('cancel')))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: _save, child: Text(I18n.t('save')))),
          ]),
        ],
      ),
    );
  }
}
