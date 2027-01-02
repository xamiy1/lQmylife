import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/fit_data.dart';
import 'exercise_library_page.dart';
import 'fitlife_page.dart';
import 'health_page.dart' show tr;

/// Exercises landing (web routes['health-exercise'], the version at health-exercise line 4906):
/// search plans, add a plan, filter by all/active/paused, and open today, weekly plans, edit,
/// pause/activate and progress.
class ExerciseLandingPage extends StatefulWidget {
  const ExerciseLandingPage({super.key, required this.app});
  final AppState app;
  @override
  State<ExerciseLandingPage> createState() => _ExerciseLandingPageState();
}

class _ExerciseLandingPageState extends State<ExerciseLandingPage> {
  String _filter = 'all';
  String _query = '';

  List<Map<String, dynamic>> get _plans => (fitOf(widget.app.db)['plans'] as List).whereType<Map<String, dynamic>>().toList();

  void _cycleFilter() {
    // Web: all -> active -> paused -> all
    setState(() => _filter = _filter == 'all' ? 'active' : (_filter == 'active' ? 'paused' : 'all'));
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  void _toggle(Map<String, dynamic> p) {
    // Web: flips `active` only.
    p['active'] = !(p['active'] == true);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Web: no trim on the query; case-insensitive contains on the name.
    final q = _query.toLowerCase();
    final shown = _plans.where((p) {
      final byFilter = _filter == 'all' || (_filter == 'active' ? p['active'] == true : p['active'] != true);
      final byQuery = _query.isEmpty || p['name'].toString().toLowerCase().contains(q);
      return byFilter && byQuery;
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('التمارين', 'Exercises'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('بحث في الخطط', 'Search plans'),
                isDense: true,
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
              ),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton(onPressed: () => _open(PlanEditorPage(app: widget.app)), child: const Text('＋')),
          const SizedBox(width: 6),
          OutlinedButton(onPressed: _cycleFilter, child: Text('☷ ${tr('فلتر', 'Filter')}')),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OutlinedButton(onPressed: () => setState(() => _filter = 'all'), child: Text(tr('الكل', 'All'))),
          OutlinedButton(onPressed: () => setState(() => _filter = 'active'), child: Text(tr('نشطة', 'Active'))),
          OutlinedButton(onPressed: () => setState(() => _filter = 'paused'), child: Text(tr('متوقفة', 'Paused'))),
          OutlinedButton(
            onPressed: () => _open(FitLifePage(app: widget.app, initialTab: 'today')),
            child: Text(tr('جدول اليوم', 'Today')),
          ),
          OutlinedButton(
            onPressed: () => _open(WeeklyPlansPage(app: widget.app)),
            child: Text(tr('الخطط الجاهزة', 'Weekly plans')),
          ),
        ]),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Center(child: Text(tr('لا توجد خطط بعد. اضغط + لإضافة خطة.', 'No plans yet. Press + to add a plan.'), textAlign: TextAlign.center)),
            ),
          ),
        for (final p in shown)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${fitTrainingDays(p)} ${tr('أيام تدريب', 'training days')}'),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  OutlinedButton(onPressed: () => _open(PlanEditorPage(app: widget.app, initial: p)), child: Text(tr('تعديل', 'Edit'))),
                  OutlinedButton(
                    onPressed: () => _toggle(p),
                    child: Text(p['active'] == true ? tr('إيقاف', 'Pause') : tr('تفعيل', 'Activate')),
                  ),
                  OutlinedButton(
                    onPressed: () => _open(FitLifePage(app: widget.app, initialTab: 'progress')),
                    child: Text(tr('متابعة', 'Progress')),
                  ),
                ]),
              ]),
            ),
          ),
      ],
    );
  }
}
