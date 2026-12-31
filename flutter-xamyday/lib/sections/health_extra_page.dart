import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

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
