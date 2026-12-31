import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/exercise_data.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'fitlife_page.dart' show fitDayKeys, fitDayName, fitOf;
import 'health_page.dart' show tr;

class FitCategory {
  const FitCategory(this.id, this.label);
  final String id;
  final String label;
}

/// Same ids and order as the web CAT_KEYS.
List<FitCategory> fitCategories() {
  final ar = I18n.ar;
  return [
    FitCategory('chest', ar ? 'الصدر' : 'Chest'),
    FitCategory('back', ar ? 'الظهر' : 'Back'),
    FitCategory('legs', ar ? 'الأرجل' : 'Legs'),
    FitCategory('shoulders', ar ? 'الأكتاف' : 'Shoulders'),
    FitCategory('arms', ar ? 'الذراعين' : 'Arms'),
    FitCategory('abs', ar ? 'البطن' : 'Abs'),
    FitCategory('cardio', ar ? 'كارديو' : 'Cardio'),
    FitCategory('flex', ar ? 'مرونة' : 'Flexibility'),
  ];
}

List<Exercise> exerciseDb() => I18n.ar ? exerciseDbAr : exerciseDbEn;

String _diffLabel(int d) => d == 1 ? tr('سهل', 'Easy') : d == 2 ? tr('متوسط', 'Medium') : tr('صعب', 'Hard');

Color _diffColor(int d) => d == 1 ? Colors.green : d == 2 ? Colors.orange : Colors.red;

String _levelLabel(String l) {
  switch (l) {
    case 'beginner':
      return tr('مبتدئ', 'Beginner');
    case 'intermediate':
      return tr('متوسط', 'Intermediate');
    default:
      return tr('متقدم', 'Advanced');
  }
}

/// Exercise library (web routes['health-exdb']).
class ExerciseLibraryPage extends StatefulWidget {
  const ExerciseLibraryPage({super.key});
  @override
  State<ExerciseLibraryPage> createState() => _ExerciseLibraryPageState();
}

class _ExerciseLibraryPageState extends State<ExerciseLibraryPage> {
  String _cat = 'all';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = exerciseDb();
    final byCat = _cat == 'all' ? all : all.where((e) => e.cat == _cat).toList();
    final q = _query.trim().toLowerCase();
    final items = q.isEmpty
        ? byCat
        : byCat.where((e) => e.name.toLowerCase().contains(q) || e.muscles.toLowerCase().contains(q) || e.desc.toLowerCase().contains(q)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('exercise_library'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ChoiceChip(
            label: Text('${tr('الكل', 'All')} (${all.length})'),
            selected: _cat == 'all',
            onSelected: (_) => setState(() => _cat = 'all'),
          ),
          for (final c in fitCategories())
            ChoiceChip(
              label: Text(c.label),
              selected: _cat == c.id,
              onSelected: (_) => setState(() => _cat = c.id),
            ),
        ]),
        const SizedBox(height: 12),
        if (items.isEmpty) EmptyState('—'),
        for (final e in items)
          Card(
            child: ListTile(
              title: Text(e.name),
              subtitle: Text('${e.muscles} · ${e.equip}'),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: _diffColor(e.diff).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                child: Text(_diffLabel(e.diff), style: TextStyle(color: _diffColor(e.diff), fontWeight: FontWeight.w700)),
              ),
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(e.name),
                  content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e.muscles} · ${e.equip} · ${_diffLabel(e.diff)}'),
                    const SizedBox(height: 10),
                    Text(e.desc),
                    const SizedBox(height: 10),
                    Text(e.tip, style: const TextStyle(fontStyle: FontStyle.italic)),
                  ]),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('close')))],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PlanTemplate {
  PlanTemplate(this.id, this.name, this.goal, this.level, this.days);
  final String id;
  final String name;
  final String goal;
  final String level;
  final Map<String, List<Map<String, dynamic>>> days;

  int get trainingDays => days.values.where((l) => l.isNotEmpty).length;
}

/// Port of the web planTemplates(): 120 deterministic plans built from the library.
List<PlanTemplate> buildPlanTemplates() {
  final all = exerciseDb();
  final cats = fitCategories();
  const levels = ['beginner', 'intermediate', 'advanced'];
  final out = <PlanTemplate>[];
  for (var i = 0; i < 120; i++) {
    final cat = cats[i % cats.length];
    final pool = all.where((e) => e.cat == cat.id).toList();
    final src = pool.isNotEmpty ? pool : all;
    final count = min(5, src.length);
    final chosen = [for (var j = 0; j < count; j++) src[(i * 3 + j * 2) % src.length]];
    final schedule = {for (final d in fitDayKeys) d: <Map<String, dynamic>>[]};
    final picks = [fitDayKeys[i % 7], fitDayKeys[(i + 2) % 7], fitDayKeys[(i + 4) % 7]];
    for (var j = 0; j < picks.length; j++) {
      // JS: chosen.slice(j % 2, j % 2 + 3)
      final from = min(j % 2, chosen.length);
      final to = min(j % 2 + 3, chosen.length);
      for (var k = from; k < to; k++) {
        schedule[picks[j]]!.add({'name': chosen[k].name, 'sets': '3', 'reps': '10', 'rest': '60', 'done': false});
      }
    }
    out.add(PlanTemplate('hf_template_$i', '${tr('خطة ', 'Plan ')}${i + 1} · ${cat.label}', cat.label, levels[i % 3], schedule));
  }
  return out;
}

/// Ready weekly plans (web routes['health-weekly-plans']).
class WeeklyPlansPage extends StatefulWidget {
  const WeeklyPlansPage({super.key, required this.app});
  final AppState app;
  @override
  State<WeeklyPlansPage> createState() => _WeeklyPlansPageState();
}

class _WeeklyPlansPageState extends State<WeeklyPlansPage> {
  String _query = '';
  String _level = 'all';
  String _goal = 'all';

  @override
  Widget build(BuildContext context) {
    final templates = buildPlanTemplates();
    final q = _query.trim().toLowerCase();
    final shown = templates.where((p) =>
        (q.isEmpty || p.name.toLowerCase().contains(q)) &&
        (_level == 'all' || p.level == _level) &&
        (_goal == 'all' || p.goal == _goal)).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الخطط الأسبوعية الجاهزة', 'Ready weekly plans'), style: Theme.of(context).textTheme.headlineSmall),
        Text(tr('120 خطة قابلة للمعاينة والتخصيص قبل الإضافة.', '120 plans to preview and customise before adding.')),
        const SizedBox(height: 10),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _level,
              decoration: InputDecoration(labelText: tr('المستوى', 'Level')),
              items: [
                DropdownMenuItem(value: 'all', child: Text(tr('كل المستويات', 'All levels'))),
                for (final l in ['beginner', 'intermediate', 'advanced']) DropdownMenuItem(value: l, child: Text(_levelLabel(l))),
              ],
              onChanged: (v) => setState(() => _level = v ?? 'all'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _goal,
              decoration: InputDecoration(labelText: tr('التصنيف', 'Category')),
              items: [
                DropdownMenuItem(value: 'all', child: Text(tr('كل التصنيفات', 'All categories'))),
                for (final c in fitCategories()) DropdownMenuItem(value: c.label, child: Text(c.label)),
              ],
              onChanged: (v) => setState(() => _goal = v ?? 'all'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (shown.isEmpty) EmptyState('—'),
        for (final p in shown)
          Card(
            child: ListTile(
              title: Text(p.name),
              subtitle: Text('${p.goal} · ${_levelLabel(p.level)} · ${p.trainingDays} ${tr('أيام تدريب', 'training days')}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TemplatePreviewPage(app: widget.app, template: p))),
            ),
          ),
      ],
    );
  }
}

/// Preview of one template; "add" stores an editable copy in the user's plans (inactive), like the web app.
class TemplatePreviewPage extends StatelessWidget {
  const TemplatePreviewPage({super.key, required this.app, required this.template});
  final AppState app;
  final PlanTemplate template;

  void _add(BuildContext context) {
    final f = fitOf(app.db);
    (f['plans'] as List).insert(0, {
      'id': uid(),
      'name': '${tr('نسخة مخصصة: ', 'Custom: ')}${template.name}',
      'goal': template.goal,
      'level': template.level,
      'days': {for (final d in fitDayKeys) d: [for (final ex in template.days[d] ?? const []) Map<String, dynamic>.from(ex)]},
      'active': false,
      'startDate': DateTime.now().millisecondsSinceEpoch,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    app.save();
    showToast(context, tr('تمت إضافة الخطة إلى خططك (متوقفة)', 'Plan added to your plans (paused)'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(template.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${template.goal} · ${_levelLabel(template.level)}', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          for (final d in fitDayKeys)
            if ((template.days[d] ?? const []).isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(fitDayName(d), style: const TextStyle(fontWeight: FontWeight.w800)),
                    for (final ex in template.days[d]!)
                      Text('• ${ex['name']} — ${ex['sets']} × ${ex['reps']} · ${ex['rest']}s'),
                  ]),
                ),
              ),
          const SizedBox(height: 10),
          FilledButton(onPressed: () => _add(context), child: Text(tr('معاينة وإضافة نسخة', 'Add a copy to my plans'))),
        ],
      ),
    );
  }
}
