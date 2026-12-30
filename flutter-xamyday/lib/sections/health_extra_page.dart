import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Exercise log for today (web routes['health-exercise']).
/// The web app uses a fixed list of exercise types; here the type is free text.
class ExercisePage extends StatefulWidget {
  const ExercisePage({super.key, required this.app});
  final AppState app;
  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
  final TextEditingController _type = TextEditingController();
  final TextEditingController _minutes = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _search = TextEditingController();
  String _query = '';

  List<Map<String, dynamic>> get _all => listOf(widget.app.db, 'exercises');

  void _add() {
    final m = int.tryParse(_minutes.text.trim());
    if (m == null || m < 1) return showToast(context, tr('أدخل مدة صحيحة بالدقائق', 'Enter a valid number of minutes'));
    final type = _type.text.trim().isEmpty ? tr('تمرين', 'Exercise') : _type.text.trim();
    (widget.app.db['exercises'] as List).insert(0, {
      'id': uid(),
      'date': todayKey(),
      'type': type,
      'minutes': m,
      'note': _note.text.trim(),
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _type.clear();
    _minutes.clear();
    _note.clear();
    widget.app.save();
    setState(() {});
  }

  void _delete(Map<String, dynamic> e) {
    (widget.app.db['exercises'] as List).removeWhere((x) => x is Map && x['id'] == e['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final today = todayKey();
    final todays = _all.where((e) => e['date'] == today).toList();
    final todayMin = todays.fold<int>(0, (a, e) => a + ((e['minutes'] ?? 0) as num).toInt());
    final items = filterList(_all, _query, ['type', 'note']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('التمارين', 'Exercise'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text('$todayMin ${tr('دقيقة', 'min')}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              Text(tr('تمارين اليوم: ${todays.length}', 'Sessions today: ${todays.length}')),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _type, decoration: InputDecoration(labelText: tr('نوع التمرين', 'Exercise type'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(
                controller: _minutes,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('المدة بالدقائق', 'Minutes'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(controller: _note, decoration: InputDecoration(labelText: tr('ملاحظة', 'Note'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              FilledButton(onPressed: _add, child: Text(tr('إضافة تمرين', 'Add exercise'))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 8),
        if (items.isEmpty)
          EmptyState(tr('لا توجد تمارين مسجلة', 'No exercises logged'))
        else
          for (final e in items)
            Card(
              child: ListTile(
                title: Text('${e['type']} — ${e['minutes']} ${tr('دقيقة', 'min')}'),
                subtitle: Text('${e['date']}${(e['note'] ?? '').toString().isEmpty ? '' : ' • ${e['note']}'}'),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(e)),
              ),
            ),
      ],
    );
  }
}

/// Weight readings (web routes['health-weight']): 20–300 kg.
class WeightPage extends StatefulWidget {
  const WeightPage({super.key, required this.app});
  final AppState app;
  @override
  State<WeightPage> createState() => _WeightPageState();
}

class _WeightPageState extends State<WeightPage> {
  final TextEditingController _kg = TextEditingController();
  final TextEditingController _note = TextEditingController();

  List<Map<String, dynamic>> get _all {
    final list = listOf(widget.app.db, 'weights');
    list.sort((a, b) => ((b['created'] ?? 0) as num).compareTo((a['created'] ?? 0) as num));
    return list;
  }

  void _add() {
    final kg = double.tryParse(_kg.text.trim().replaceAll(',', '.'));
    if (kg == null || kg < 20 || kg > 300) return showToast(context, tr('الوزن يجب أن يكون بين 20 و300 كغ', 'Weight must be between 20 and 300 kg'));
    (widget.app.db['weights'] as List).insert(0, {
      'id': uid(),
      'kg': kg,
      'note': _note.text.trim(),
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _kg.clear();
    _note.clear();
    widget.app.save();
    setState(() {});
  }

  void _delete(Map<String, dynamic> w) {
    (widget.app.db['weights'] as List).removeWhere((x) => x is Map && x['id'] == w['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _all;
    final last = items.isNotEmpty ? items.first : null;
    final prev = items.length > 1 ? items[1] : null;
    String diff = '';
    if (last != null && prev != null) {
      final d = ((last['kg'] as num) - (prev['kg'] as num)).toDouble();
      diff = '${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)} ${tr('كغ', 'kg')}';
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الوزن', 'Weight'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(last == null ? '—' : '${last['kg']} ${tr('كغ', 'kg')}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              Text(diff.isEmpty ? tr('آخر قراءة', 'Last reading') : '${tr('التغيير', 'Change')}: $diff'),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _kg,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr('الوزن بالكيلوغرام', 'Weight in kg'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              TextField(controller: _note, decoration: InputDecoration(labelText: tr('ملاحظة', 'Note'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              FilledButton(onPressed: _add, child: Text(tr('تسجيل الوزن', 'Save reading'))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(tr('لا توجد قراءات بعد', 'No readings yet'))
        else
          for (final w in items)
            Card(
              child: ListTile(
                title: Text('${w['kg']} ${tr('كغ', 'kg')}'),
                subtitle: Text(formatDateTime((w['created'] as num).toInt()) + ((w['note'] ?? '').toString().isEmpty ? '' : ' • ${w['note']}')),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(w)),
              ),
            ),
      ],
    );
  }
}
