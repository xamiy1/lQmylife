import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/fitlife_week.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Day keys in the same order as the web app (sunday first).
const List<String> fitDayKeys = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

String fitDayName(String key) {
  const en = {
    'sunday': 'Sunday', 'monday': 'Monday', 'tuesday': 'Tuesday', 'wednesday': 'Wednesday',
    'thursday': 'Thursday', 'friday': 'Friday', 'saturday': 'Saturday',
  };
  const ar = {
    'sunday': 'الأحد', 'monday': 'الاثنين', 'tuesday': 'الثلاثاء', 'wednesday': 'الأربعاء',
    'thursday': 'الخميس', 'friday': 'الجمعة', 'saturday': 'السبت',
  };
  return (I18n.ar ? ar : en)[key] ?? key;
}

/// Makes sure DB.fitlife has the web shape: {plans, todayDone, completedWeeks}.
Map<String, dynamic> fitOf(Map<String, dynamic> db) {
  if (db['fitlife'] is! Map) db['fitlife'] = <String, dynamic>{};
  final f = db['fitlife'] as Map;
  if (f['plans'] is! List) f['plans'] = <dynamic>[];
  if (f['todayDone'] is! Map) f['todayDone'] = <String, dynamic>{};
  if (f['completedWeeks'] is! Map) f['completedWeeks'] = <String, dynamic>{};
  return f.cast<String, dynamic>();
}

/// FitLife (web routes['health-fitlife']). Ported: plans, activation, plan days, today's checklist, progress.
/// Not ported yet: the 120 ready templates, the exercise library, and the weekly completion points.
class FitLifePage extends StatefulWidget {
  const FitLifePage({super.key, required this.app});
  final AppState app;
  @override
  State<FitLifePage> createState() => _FitLifePageState();
}

class _FitLifePageState extends State<FitLifePage> {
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

  String _tab = 'myPlans';

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${tr('اللياقة', 'FitLife')} Pro', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'myPlans', label: Text(tr('الخطط', 'Plans'))),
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

  List<Map<String, dynamic>> get _plans {
    final f = fitOf(widget.app.db);
    return (f['plans'] as List).whereType<Map<String, dynamic>>().toList();
  }

  Widget _plansTab(BuildContext context) {
    final plans = _plans;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton.icon(
        onPressed: _addPlan,
        icon: const Icon(Icons.add),
        label: Text(tr('خطة جديدة', 'New plan')),
      ),
      const SizedBox(height: 10),
      if (plans.isEmpty) EmptyState(tr('لا توجد خطط بعد', 'No plans yet')),
      for (final p in plans)
        Card(
          child: ListTile(
            title: Text(p['name'].toString()),
            subtitle: Text('${_exerciseCount(p)} ${tr('تمرين في الأسبوع', 'exercises per week')} · ${p['active'] == true ? tr('نشطة', 'Active') : tr('متوقفة', 'Paused')}'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanEditorPage(app: widget.app, planId: p['id'].toString()))).then((_) => setState(() {})),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(value: p['active'] == true, onChanged: (v) => _setActive(p, v)),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
            ]),
          ),
        ),
    ]);
  }

  int _exerciseCount(Map<String, dynamic> p) {
    final days = p['days'] as Map?;
    if (days == null) return 0;
    return days.values.fold<int>(0, (a, v) => a + (v is List ? v.length : 0));
  }

  Future<void> _addPlan() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('خطة جديدة', 'New plan')),
        content: TextField(controller: ctrl, decoration: InputDecoration(labelText: tr('اسم الخطة', 'Plan name'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(I18n.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(I18n.t('save'))),
        ],
      ),
    );
    final name = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || !mounted) return;
    if (name.isEmpty) return showToast(context, tr('اكتب اسم الخطة', 'Write a plan name'));
    final f = fitOf(widget.app.db);
    (f['plans'] as List).insert(0, {
      'id': uid(),
      'name': name,
      'days': {for (final d in fitDayKeys) d: <dynamic>[]},
      'active': false,
      'startDate': DateTime.now().millisecondsSinceEpoch,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    widget.app.save();
    setState(() {});
  }

  void _setActive(Map<String, dynamic> p, bool v) {
    p['active'] = v;
    if (v) p['startDate'] = DateTime.now().millisecondsSinceEpoch;
    widget.app.save();
    setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final ok = await confirmDialog(context, I18n.t('delete'), tr('هل تريد حذف هذه الخطة؟', 'Delete this plan?'));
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
      final list = (p['days'] as Map?)?[day] as List? ?? const [];
      for (var i = 0; i < list.length; i++) {
        final ex = list[i] as Map;
        final key = '${p['id']}_${date}_${day}_$i';
        final isDone = done[key] == true;
        items.add(Card(
          child: ListTile(
            leading: Icon(isDone ? Icons.check_circle : Icons.radio_button_unchecked),
            title: Text(ex['name'].toString(), style: TextStyle(decoration: isDone ? TextDecoration.lineThrough : null)),
            subtitle: Text('${p['name']} · ${ex['sets'] ?? 3} ${tr('جولات', 'sets')} × ${ex['reps'] ?? 10}'),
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
      Text(tr('تمارين اليوم', 'Today\'s exercises'), style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      if (items.isEmpty) EmptyState(tr('لا توجد تمارين مجدولة اليوم', 'No exercises scheduled today')),
      ...items,
    ]);
  }

  Widget _progress(BuildContext context) {
    final f = fitOf(widget.app.db);
    final done = (f['todayDone'] as Map).values.where((v) => v == true).length;
    final active = _plans.where((p) => p['active'] == true).length;
    final weeks = (f['completedWeeks'] as Map).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _metric(context, tr('الخطط النشطة', 'Active plans'), '$active'),
      const SizedBox(height: 10),
      _metric(context, tr('التمارين المنجزة', 'Exercises completed'), '$done'),
      const SizedBox(height: 10),
      _metric(context, tr('الأسابيع المكتملة', 'Completed weeks'), '$weeks'),
    ]);
  }

  Widget _metric(BuildContext context, String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

/// Edits the exercises of one plan, day by day.
class PlanEditorPage extends StatefulWidget {
  const PlanEditorPage({super.key, required this.app, required this.planId});
  final AppState app;
  final String planId;
  @override
  State<PlanEditorPage> createState() => _PlanEditorPageState();
}

class _PlanEditorPageState extends State<PlanEditorPage> {
  Map<String, dynamic>? get _plan {
    final list = (fitOf(widget.app.db)['plans'] as List).whereType<Map<String, dynamic>>();
    for (final p in list) {
      if (p['id'] == widget.planId) return p;
    }
    return null;
  }

  Future<void> _addExercise(String day) async {
    final name = TextEditingController();
    final sets = TextEditingController(text: '3');
    final reps = TextEditingController(text: '10');
    final rest = TextEditingController(text: '60');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('إضافة تمرين', 'Add exercise')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: tr('اسم التمرين', 'Exercise name'))),
            TextField(controller: sets, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('الجولات', 'Sets'))),
            TextField(controller: reps, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('التكرار', 'Reps'))),
            TextField(controller: rest, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('الراحة (ثانية)', 'Rest (seconds)'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(I18n.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(I18n.t('save'))),
        ],
      ),
    );
    final n = name.text.trim();
    final s = sets.text.trim(), r = reps.text.trim(), re = rest.text.trim();
    name.dispose();
    sets.dispose();
    reps.dispose();
    rest.dispose();
    if (ok != true || !mounted) return;
    if (n.isEmpty) return showToast(context, tr('اكتب اسم التمرين', 'Write the exercise name'));
    final plan = _plan;
    if (plan == null) return;
    final days = plan['days'] as Map;
    days[day] ??= <dynamic>[];
    (days[day] as List).add({
      'name': n,
      'sets': int.tryParse(s) ?? 3,
      'reps': int.tryParse(r) ?? 10,
      'rest': int.tryParse(re) ?? 60,
      'done': false,
    });
    widget.app.save();
    setState(() {});
  }

  void _removeExercise(String day, int index) {
    final plan = _plan;
    if (plan == null) return;
    ((plan['days'] as Map)[day] as List).removeAt(index);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(title: Text(plan?['name']?.toString() ?? tr('الخطة', 'Plan'))),
      body: plan == null
          ? EmptyState(tr('الخطة غير موجودة', 'Plan not found'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final day in fitDayKeys)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: Text(fitDayName(day), style: const TextStyle(fontWeight: FontWeight.w800))),
                          IconButton(icon: const Icon(Icons.add), onPressed: () => _addExercise(day)),
                        ]),
                        for (var i = 0; i < (((plan['days'] as Map)[day] as List?)?.length ?? 0); i++)
                          ListTile(
                            dense: true,
                            title: Text(((plan['days'] as Map)[day] as List)[i]['name'].toString()),
                            subtitle: Text(
                                '${((plan['days'] as Map)[day] as List)[i]['sets']} × ${((plan['days'] as Map)[day] as List)[i]['reps']} · ${((plan['days'] as Map)[day] as List)[i]['rest']}s'),
                            trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _removeExercise(day, i)),
                          ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
