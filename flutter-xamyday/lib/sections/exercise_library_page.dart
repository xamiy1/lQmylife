import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/exercise_data.dart';
import '../core/fit_data.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'fitlife_page.dart';
import 'health_page.dart' show tr;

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

  void _showDetail(Exercise e) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(e.name),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${e.muscles} · ${e.equip}')),
            _badge(e.diff),
          ]),
          const SizedBox(height: 10),
          Text(e.desc),
          const SizedBox(height: 10),
          Text(e.tip),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('close')))],
      ),
    );
  }

  Widget _badge(int diff) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: _diffColor(diff).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
      child: Text(_diffLabel(diff), style: TextStyle(color: _diffColor(diff), fontWeight: FontWeight.w700)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = exerciseDb();
    final byCat = exercisesByCat(_cat);
    // Web filterList: case-insensitive contains on name, muscles and desc; the query is not trimmed.
    final lq = _query.toLowerCase();
    final items = _query.isEmpty
        ? byCat
        : byCat.where((e) => e.name.toLowerCase().contains(lq) || e.muscles.toLowerCase().contains(lq) || e.desc.toLowerCase().contains(lq)).toList();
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
            child: InkWell(
              onTap: () => _showDetail(e),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                    _badge(e.diff),
                  ]),
                  const SizedBox(height: 4),
                  Text('${e.muscles} · ${e.equip}', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text(e.desc),
                  const SizedBox(height: 6),
                  Text(e.tip, style: const TextStyle(fontStyle: FontStyle.italic)),
                ]),
              ),
            ),
          ),
      ],
    );
  }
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

  // Web: the customised copy is a draft; it is stored only when saved in the editor.
  Future<void> _preview(PlanTemplate t) async {
    final draft = <String, dynamic>{
      'id': uid(),
      'name': '${tr('نسخة مخصصة: ', 'Custom: ')}${t.name}',
      'goal': t.goal,
      'level': t.level,
      'days': {for (final d in fitDayKeys) d: [for (final ex in t.days[d] ?? const []) Map<String, dynamic>.from(ex)]},
      'active': false,
      'startDate': t.startDate,
      'created': t.startDate,
    };
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanEditorPage(app: widget.app, initial: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final templates = buildPlanTemplates(DateTime.now().millisecondsSinceEpoch);
    final q = _query.toLowerCase();
    final shown = templates
        .where((p) =>
            (q.isEmpty || p.name.toLowerCase().contains(q)) &&
            (_level == 'all' || p.level == _level) &&
            (_goal == 'all' || p.goal == _goal))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الخطط الأسبوعية الجاهزة', 'Ready weekly plans'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(tr('120 خطة قابلة للمعاينة والتعديل قبل تفعيلها.', '120 plans to preview and customise before activation.')),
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
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                // Web shows the raw level key here.
                Text('${p.goal} · ${p.level} · ${p.trainingDays} ${tr('أيام تدريب', 'training days')}'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _preview(p),
                  child: Text(tr('معاينة وتخصيص قبل الإضافة', 'Preview and customise')),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
