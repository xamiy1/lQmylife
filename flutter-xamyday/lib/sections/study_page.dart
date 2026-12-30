import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Makes sure DB.study has the same shape as the web app's ensureStudyData().
Map<String, dynamic> studyOf(Map<String, dynamic> db) {
  if (db['study'] is! Map) db['study'] = <String, dynamic>{};
  final s = db['study'] as Map;
  for (final k in ['tasks', 'sessions', 'subjects', 'grades']) {
    if (s[k] is! List) s[k] = <dynamic>[];
  }
  return s.cast<String, dynamic>();
}

List<Map<String, dynamic>> _maps(Map<String, dynamic> db, String key) {
  final list = studyOf(db)[key] as List;
  return list.whereType<Map<String, dynamic>>().toList();
}

String _fmtSeconds(int s) {
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '${two(h)}:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

// ---------------------------------------------------------------- tasks

class StudyTasksPage extends StatefulWidget {
  const StudyTasksPage({super.key, required this.app});
  final AppState app;
  @override
  State<StudyTasksPage> createState() => _StudyTasksPageState();
}

class _StudyTasksPageState extends State<StudyTasksPage> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _subject = TextEditingController();
  final TextEditingController _due = TextEditingController();
  String _query = '';

  void _add() {
    final t = _text.text.trim();
    if (t.isEmpty) return showToast(context, tr('اكتب مهمة', 'Write a task'));
    final subj = _subject.text.trim();
    final s = studyOf(widget.app.db);
    if (subj.isNotEmpty && !(s['subjects'] as List).contains(subj)) (s['subjects'] as List).add(subj);
    (s['tasks'] as List).insert(0, {
      'id': uid(),
      'text': t,
      'subject': subj,
      'due': _due.text.trim(),
      'done': false,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _text.clear();
    _subject.clear();
    _due.clear();
    widget.app.save();
    setState(() {});
  }

  void _toggle(Map<String, dynamic> t) {
    t['done'] = t['done'] != true;
    widget.app.save();
    setState(() {});
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await confirmDialog(context, tr('حذف', 'Delete'), tr('هل تريد حذف هذه المهمة؟', 'Delete this task?'));
    if (!ok) return;
    (studyOf(widget.app.db)['tasks'] as List).removeWhere((x) => x is Map && x['id'] == t['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final all = _maps(widget.app.db, 'tasks');
    final items = filterList(all, _query, ['text', 'subject']);
    final done = all.where((t) => t['done'] == true).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('مهامي الدراسية', 'My study tasks'), style: Theme.of(context).textTheme.headlineSmall),
        Text('$done / ${all.length} ${tr('مكتملة', 'done')}'),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _text, decoration: InputDecoration(labelText: tr('عنوان المهمة', 'Task'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: _subject, decoration: InputDecoration(labelText: tr('المادة', 'Subject'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: _due, decoration: InputDecoration(labelText: tr('تاريخ التسليم (YYYY-MM-DD)', 'Due date (YYYY-MM-DD)'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              FilledButton(onPressed: _add, child: Text(tr('إضافة', 'Add'))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 8),
        if (items.isEmpty)
          EmptyState(tr('لا توجد مهام', 'No tasks'))
        else
          for (final t in items)
            Card(
              child: ListTile(
                leading: Checkbox(value: t['done'] == true, onChanged: (_) => _toggle(t)),
                title: Text(t['text'].toString(), style: TextStyle(decoration: t['done'] == true ? TextDecoration.lineThrough : null)),
                subtitle: Text([
                  if ((t['subject'] ?? '').toString().isNotEmpty) t['subject'].toString(),
                  if ((t['due'] ?? '').toString().isNotEmpty) '${tr('التسليم', 'Due')}: ${t['due']}',
                ].join(' • ')),
                trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(t)),
              ),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------- grades

/// Grade records (web routes['study-grades']). Percent = score / total * 100.
class StudyGradesPage extends StatefulWidget {
  const StudyGradesPage({super.key, required this.app});
  final AppState app;
  @override
  State<StudyGradesPage> createState() => _StudyGradesPageState();
}

class _StudyGradesPageState extends State<StudyGradesPage> {
  final TextEditingController _subject = TextEditingController();
  final TextEditingController _exam = TextEditingController();
  final TextEditingController _score = TextEditingController();
  final TextEditingController _total = TextEditingController();

  void _add() {
    final score = double.tryParse(_score.text.trim().replaceAll(',', '.'));
    final total = double.tryParse(_total.text.trim().replaceAll(',', '.'));
    if (_subject.text.trim().isEmpty) return showToast(context, tr('أدخل المادة', 'Enter the subject'));
    if (score == null || total == null || total <= 0 || score < 0 || score > total) {
      return showToast(context, tr('أدخل درجة صحيحة (الدرجة ≤ المجموع الكلي)', 'Enter a valid score (score ≤ total)'));
    }
    (studyOf(widget.app.db)['grades'] as List).insert(0, {
      'id': uid(),
      'subject': _subject.text.trim(),
      'exam': _exam.text.trim(),
      'score': score,
      'total': total,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _subject.clear();
    _exam.clear();
    _score.clear();
    _total.clear();
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final grades = _maps(widget.app.db, 'grades');
    double avg = 0;
    if (grades.isNotEmpty) {
      avg = grades.fold<double>(0, (a, g) {
        final total = (g['total'] as num).toDouble();
        return a + (total > 0 ? (g['score'] as num).toDouble() / total * 100 : 0);
      }) / grades.length;
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الدرجات', 'Grades'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Text(grades.isEmpty ? '—' : '${avg.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              Text(tr('متوسط الدرجات المسجلة', 'Average of saved grades')),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _subject, decoration: InputDecoration(labelText: tr('المادة', 'Subject'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: _exam, decoration: InputDecoration(labelText: tr('الاختبار', 'Exam'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: _score, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('الدرجة', 'Score'), border: const OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _total, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('المجموع', 'Total'), border: const OutlineInputBorder()))),
              ]),
              const SizedBox(height: 8),
              FilledButton(onPressed: _add, child: Text(tr('حفظ الدرجة', 'Save grade'))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (grades.isEmpty)
          EmptyState(tr('لا توجد درجات محفوظة', 'No saved grades'))
        else
          for (final g in grades)
            Card(
              child: ListTile(
                title: Text(g['subject'].toString()),
                subtitle: Text('${g['exam']} · ${(g['score'] as num).toStringAsFixed(2)} / ${(g['total'] as num).toStringAsFixed(2)} · ${((g['score'] as num) / (g['total'] as num) * 100).toStringAsFixed(1)}%'),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    final ok = await confirmDialog(context, tr('حذف', 'Delete'), tr('حذف سجل الدرجة؟', 'Delete this grade record?'));
                    if (!ok) return;
                    (studyOf(widget.app.db)['grades'] as List).removeWhere((x) => x is Map && x['id'] == g['id']);
                    widget.app.save();
                    setState(() {});
                  },
                ),
              ),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------- timer

/// Count-up or countdown study timer (web routes['study-timer']).
/// Sessions shorter than 5 seconds are not saved, like studySaveSession().
class StudyTimerPage extends StatefulWidget {
  const StudyTimerPage({super.key, required this.app});
  final AppState app;
  @override
  State<StudyTimerPage> createState() => _StudyTimerPageState();
}

class _StudyTimerPageState extends State<StudyTimerPage> {
  Timer? _ticker;
  bool _countdown = false;
  int _minutes = 25;
  int _elapsed = 0; // seconds in the current session
  DateTime? _startedAt;

  bool get _running => _ticker != null;

  int get _shown {
    if (_countdown) return (_minutes * 60 - _elapsed).clamp(0, _minutes * 60).toInt();
    return _elapsed;
  }

  void _toggle() {
    if (_running) {
      _ticker?.cancel();
      _ticker = null;
      setState(() {});
      return;
    }
    _startedAt ??= DateTime.now();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsed++;
      if (_countdown && _elapsed >= _minutes * 60) {
        _finish();
        return;
      }
      setState(() {});
    });
    setState(() {});
  }

  void _finish() {
    _ticker?.cancel();
    _ticker = null;
    final duration = _elapsed;
    if (duration >= 5) {
      final s = studyOf(widget.app.db);
      final list = s['sessions'] as List;
      list.insert(0, {
        'id': uid(),
        'startedAt': (_startedAt ?? DateTime.now()).millisecondsSinceEpoch,
        'endedAt': DateTime.now().millisecondsSinceEpoch,
        'duration': duration,
        'mode': _countdown ? 'countdown' : 'countup',
        'date': todayKey(),
      });
      if (list.length > 500) list.removeRange(500, list.length);
      widget.app.save();
    }
    _elapsed = 0;
    _startedAt = null;
    if (mounted) setState(() {});
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _elapsed = 0;
    _startedAt = null;
    setState(() {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _maps(widget.app.db, 'sessions');
    final today = todayKey();
    final todaySec = sessions.where((x) => x['date'] == today).fold<int>(0, (a, x) => a + ((x['duration'] ?? 0) as num).toInt());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('مؤقّت الدراسة', 'Study timer'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('تصاعدي', 'Count up'))),
            ButtonSegment(value: true, label: Text(tr('تنازلي', 'Countdown'))),
          ],
          selected: {_countdown},
          onSelectionChanged: _running ? null : (v) => setState(() {
                _countdown = v.first;
                _elapsed = 0;
              }),
        ),
        if (_countdown) ...[
          const SizedBox(height: 8),
          Row(children: [
            Text(tr('الدقائق', 'Minutes')),
            Expanded(
              child: Slider(
                value: _minutes.toDouble(),
                min: 5,
                max: 120,
                divisions: 23,
                label: '$_minutes',
                onChanged: _running ? null : (v) => setState(() => _minutes = v.round()),
              ),
            ),
            Text('$_minutes'),
          ]),
        ],
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Text(_fmtSeconds(_shown), style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()])),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                FilledButton(onPressed: _toggle, child: Text(_running ? tr('إيقاف', 'Pause') : tr('ابدأ', 'Start'))),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _elapsed > 0 && !_running ? _finish : null, child: Text(tr('حفظ الجلسة', 'Save session'))),
                const SizedBox(width: 8),
                TextButton(onPressed: _reset, child: Text(tr('إعادة', 'Reset'))),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(_fmtSeconds(todaySec)),
            subtitle: Text(tr('إجمالي اليوم', 'Total today')),
          ),
        ),
        const SizedBox(height: 8),
        for (final x in sessions.take(10))
          Card(
            child: ListTile(
              title: Text(_fmtSeconds(((x['duration'] ?? 0) as num).toInt())),
              subtitle: Text('${x['date']} · ${x['mode'] == 'countdown' ? tr('تنازلي', 'Countdown') : tr('تصاعدي', 'Count up')}'),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- calculator

/// Basic calculator with + - * / and parentheses (web routes['general_calculator']).
class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});
  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expr = '';
  String _result = '';

  void _press(String s) {
    setState(() {
      if (s == 'C') {
        _expr = '';
        _result = '';
      } else if (s == '⌫') {
        if (_expr.isNotEmpty) _expr = _expr.substring(0, _expr.length - 1);
      } else if (s == '=') {
        try {
          final v = evaluateExpression(_expr);
          _result = v.isNaN || v.isInfinite ? tr('خطأ', 'Error') : _fmt(v);
          _expr = _result;
        } catch (_) {
          _result = tr('خطأ', 'Error');
        }
      } else {
        _expr += s;
      }
    });
  }

  String _fmt(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
    return v.toStringAsFixed(8).replaceFirst(RegExp(r'0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['C', '(', ')', '/'],
      ['7', '8', '9', '*'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['0', '.', '⌫', '='],
    ];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomRight,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Text(_expr.isEmpty ? '0' : _expr, style: const TextStyle(fontSize: 36)),
            ),
          ),
        ),
        Text(_result, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        for (final row in keys)
          Expanded(
            child: Row(children: [
              for (final k in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: FilledButton.tonal(onPressed: () => _press(k), child: Text(k, style: const TextStyle(fontSize: 20))),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

/// Recursive-descent evaluator: numbers, + - * /, unary minus, parentheses.
double evaluateExpression(String input) => _Evaluator(input.replaceAll(' ', '')).run();

class _Evaluator {
  _Evaluator(this.s);
  final String s;
  int pos = 0;

  double run() {
    final v = _expr();
    if (pos != s.length) throw const FormatException('unexpected input');
    return v;
  }

  double _expr() {
    var v = _term();
    while (pos < s.length && (s[pos] == '+' || s[pos] == '-')) {
      final op = s[pos++];
      final r = _term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double _term() {
    var v = _factor();
    while (pos < s.length && (s[pos] == '*' || s[pos] == '/')) {
      final op = s[pos++];
      final r = _factor();
      v = op == '*' ? v * r : v / r;
    }
    return v;
  }

  double _factor() {
    if (pos < s.length && s[pos] == '-') {
      pos++;
      return -_factor();
    }
    if (pos < s.length && s[pos] == '(') {
      pos++;
      final v = _expr();
      if (pos >= s.length || s[pos] != ')') throw const FormatException('missing )');
      pos++;
      return v;
    }
    final start = pos;
    while (pos < s.length && RegExp(r'[0-9.]').hasMatch(s[pos])) {
      pos++;
    }
    if (start == pos) throw const FormatException('number expected');
    return double.parse(s.substring(start, pos));
  }
}
