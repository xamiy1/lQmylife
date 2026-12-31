import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Exercise log for today (web routes['health-exercise']).
/// Exercise types are the web's fixed list (routes['health-exercise']), chosen from a dropdown.
class ExercisePage extends StatefulWidget {
  const ExercisePage({super.key, required this.app});
  final AppState app;
  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
  String? _type;
  final TextEditingController _minutes = TextEditingController();
  final TextEditingController _note = TextEditingController();
  String _query = '';

  List<Map<String, dynamic>> get _all => listOf(widget.app.db, 'exercises');

  // Web catOpts: the same seven labels, in the current language.
  static const List<String> _typesAr = ['مشي', 'جري', 'تمارين قوة', 'دراجة', 'سباحة', 'يوغا', 'أخرى'];
  static const List<String> _typesEn = ['Walk', 'Run', 'Strength', 'Bike', 'Swim', 'Yoga', 'Other'];
  List<String> get _options => I18n.ar ? _typesAr : _typesEn;

  void _add() {
    final m = int.tryParse(_minutes.text.trim());
    if (m == null || m < 1) return showToast(context, tr('أدخل مدة صحيحة بالدقائق', 'Enter a valid number of minutes'));
    final type = _type ?? _options.first;
    (widget.app.db['exercises'] as List).insert(0, {
      'id': uid(),
      'date': todayKey(),
      'type': type,
      'minutes': m,
      'note': _note.text.trim(),
      'created': DateTime.now().millisecondsSinceEpoch,
    });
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
              InputDecorator(
                decoration: InputDecoration(labelText: tr('نوع التمرين', 'Exercise type'), border: const OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _type ?? _options.first,
                    isExpanded: true,
                    items: [for (final o in _options) DropdownMenuItem(value: o, child: Text(o))],
                    onChanged: (v) => setState(() => _type = v),
                  ),
                ),
              ),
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
              Text(last == null ? '—' : '${(last['kg'] as num).toStringAsFixed(1)} ${tr('كغ', 'kg')}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('اتجاه القياسات الأخيرة', 'Recent weight trend'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (items.length > 1)
                  _trend(items.take(8).toList().reversed.toList())
                else
                  Text(tr('أضف قياسين أو أكثر لعرض الاتجاه.', 'Add at least two measurements to view a trend.')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(tr('لا توجد قراءات بعد', 'No readings yet'))
        else
          for (final w in items)
            Card(
              child: ListTile(
                title: Text('${(w['kg'] as num).toStringAsFixed(1)} ${tr('كغ', 'kg')}'),
                subtitle: Text(formatDateTime((w['created'] as num).toInt()) + ((w['note'] ?? '').toString().isEmpty ? '' : ' • ${w['note']}')),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(w)),
              ),
            ),
      ],
    );
  }

  // Web: bars scaled between the min and max of the shown readings; height = max(8, (kg-min)/range·75+20) %.
  Widget _trend(List<Map<String, dynamic>> recent) {
    final kgs = recent.map((x) => (x['kg'] as num).toDouble()).toList();
    final lo = kgs.reduce((a, b) => a < b ? a : b);
    final hi = kgs.reduce((a, b) => a > b ? a : b);
    final range = (hi - lo) < 1 ? 1.0 : (hi - lo);
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < recent.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: ((((kgs[i] - lo) / range) * 75 + 20) < 8 ? 8 : ((kgs[i] - lo) / range) * 75 + 20) / 100,
                          child: Tooltip(
                            message: '${kgs[i].toStringAsFixed(1)} ${tr('كغ', 'kg')}',
                            child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_shortDate((recent[i]['created'] as num).toInt()), style: const TextStyle(fontSize: 10)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _shortDate(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }
}
