import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_messenger.dart';
import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/study_tips.dart';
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

String _two(int n) => n.toString().padLeft(2, '0');

/// Web formatStudyTime(): mm:ss, or hh:mm:ss from one hour.
String studyFormatTime(int s) {
  final v = max(0, s);
  final h = v ~/ 3600, m = (v % 3600) ~/ 60, sec = v % 60;
  return h > 0 ? '${_two(h)}:${_two(m)}:${_two(sec)}' : '${_two(m)}:${_two(sec)}';
}

/// Web studyDurationLabel(): "1 س 5 د" / "5 دقيقة" (or English equivalents).
String studyDurationLabel(num seconds) {
  final s = seconds.toInt();
  final h = s ~/ 3600, m = (s % 3600) ~/ 60;
  if (h > 0) return '$h ${tr('س', 'h')} $m ${tr('د', 'm')}';
  return '$m ${tr('دقيقة', 'min')}';
}

String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

final RegExp _ymdPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

// ---------------------------------------------------------------- tasks

/// Study tasks (web routes['study-tasks']): search, filter dialog, add dialog with the optional
/// customize section, inline done toggle, edit, delete with confirmation.
class StudyTasksPage extends StatefulWidget {
  const StudyTasksPage({super.key, required this.app});
  final AppState app;
  @override
  State<StudyTasksPage> createState() => _StudyTasksPageState();
}

class _StudyTasksPageState extends State<StudyTasksPage> {
  String _query = '';
  String _status = 'all';
  String _priority = 'all';
  String _subject = 'all';

  List<Map<String, dynamic>> get _all => _maps(widget.app.db, 'tasks');

  List<Map<String, dynamic>> get _rows {
    final q = _query.trim().toLowerCase();
    return _all.where((t) {
      final done = t['done'] == true;
      final prio = (t['priority'] ?? 'normal').toString();
      final subj = (t['subject'] ?? '').toString();
      final textOk = q.isEmpty || (t['text'] ?? '').toString().toLowerCase().contains(q);
      final statusOk = _status == 'all' || (_status == 'done' ? done : !done);
      final priorityOk = _priority == 'all' || prio == _priority;
      final subjectOk = _subject == 'all' || subj == _subject;
      return textOk && statusOk && priorityOk && subjectOk;
    }).toList();
  }

  void _changed() {
    widget.app.save();
    setState(() {});
  }

  void _toggle(Map<String, dynamic> t) {
    t['done'] = t['done'] != true;
    t['completedAt'] = t['done'] == true ? DateTime.now().millisecondsSinceEpoch : null;
    _changed();
  }

  Future<void> _add() async {
    final subjects = ((studyOf(widget.app.db)['subjects'] as List)).map((e) => e.toString()).toList();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TaskFormDialog(subjects: subjects),
    );
    if (result == null || !mounted) return;
    final s = studyOf(widget.app.db);
    final subjectList = s['subjects'] as List;
    final subj = (result['subject'] ?? '').toString();
    if (subj.isNotEmpty && !subjectList.contains(subj)) {
      subjectList.add(subj);
      if (subjectList.length > 100) subjectList.removeAt(0);
    }
    (s['tasks'] as List).add({
      ...result,
      'id': uid(),
      'done': false,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _changed();
  }

  Future<void> _edit(Map<String, dynamic> t) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _TaskEditDialog(task: t),
    );
    if (result == null) return;
    t['text'] = result['text'];
    t['subject'] = result['subject'];
    t['due'] = result['due'];
    _changed();
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await confirmDialog(context, tr('حذف', 'Delete'), tr('هل تريد حذف هذه المهمة؟', 'Delete this task?'));
    if (!ok) return;
    (studyOf(widget.app.db)['tasks'] as List).removeWhere((x) => identical(x, t));
    _changed();
  }

  Future<void> _filter() async {
    final subjects = {for (final t in _all) if ((t['subject'] ?? '').toString().isNotEmpty) t['subject'].toString()}.toList();
    var status = _status, priority = _priority, subject = _subject;
    final apply = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(tr('فلترة المهام', 'Filter tasks')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dropdown<String>(tr('حالة المهمة', 'Task status'), status, [
                ('all', tr('كل المهام', 'All tasks')),
                ('open', tr('غير المكتملة', 'Open')),
                ('done', tr('المكتملة', 'Completed')),
              ], (v) => setLocal(() => status = v)),
              const SizedBox(height: 8),
              _dropdown<String>(tr('الأولوية', 'Priority'), priority, [
                ('all', tr('كل الأولويات', 'All priorities')),
                ('high', tr('مرتفعة', 'High')),
                ('normal', tr('عادية', 'Normal')),
                ('low', tr('منخفضة', 'Low')),
              ], (v) => setLocal(() => priority = v)),
              const SizedBox(height: 8),
              _dropdown<String>(tr('المادة', 'Subject'), subject, [
                ('all', tr('كل المواد', 'All subjects')),
                for (final s in subjects) (s, s),
              ], (v) => setLocal(() => subject = v)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setLocal(() {
                  status = 'all';
                  priority = 'all';
                  subject = 'all';
                });
              },
              child: Text(tr('إعادة ضبط', 'Reset')),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('تطبيق', 'Apply'))),
          ],
        ),
      ),
    );
    if (apply != true || !mounted) return;
    setState(() {
      _status = status;
      _priority = priority;
      _subject = subject;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('مهامي الدراسية', 'My Study Tasks'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('ابحث باسم المهمة...', 'Search by task name...'),
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: tr('فلترة', 'Filter'),
            onPressed: _filter,
            icon: const Icon(Icons.filter_alt_outlined),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: tr('إضافة مهمة', 'Add task'),
            onPressed: _add,
            icon: const Icon(Icons.add),
          ),
        ]),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(children: [
              Text(tr('لا توجد مهام دراسية', 'No study tasks'), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                tr('استخدم زر + لإضافة مهمتك الأولى.', 'Use the + button to add your first task.'),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ]),
          )
        else
          for (final t in rows) _taskCard(t),
      ],
    );
  }

  Widget _taskCard(Map<String, dynamic> t) {
    final done = t['done'] == true;
    final subject = (t['subject'] ?? '').toString();
    final due = (t['due'] ?? '').toString();
    final priority = (t['priority'] ?? 'normal').toString();
    final estimate = ((t['estimate'] ?? 0) as num).toInt();
    final notes = (t['notes'] ?? '').toString();
    final meta = [
      if (subject.isNotEmpty) subject,
      if (due.isNotEmpty) '${tr('الاستحقاق', 'Due')}: $due',
      if (priority == 'high') tr('أولوية مرتفعة', 'High priority'),
      if (priority == 'low') tr('أولوية منخفضة', 'Low priority'),
      if (estimate > 0) '$estimate ${tr('د', 'min')}',
    ].join(' · ');
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => _toggle(t),
                child: Text(
                  '${done ? '✓ ' : ''}${(t['text'] ?? '').toString()}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? muted : null,
                  ),
                ),
              ),
              if (meta.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(meta, style: TextStyle(fontSize: 11, color: muted))),
              if (notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(notes, style: TextStyle(fontSize: 12, color: muted))),
            ]),
          ),
          TextButton(onPressed: () => _edit(t), child: Text(tr('تعديل', 'Edit'))),
          IconButton(
            tooltip: tr('حذف المهمة', 'Delete task'),
            icon: const Icon(Icons.close),
            onPressed: () => _delete(t),
          ),
        ]),
      ),
    );
  }

  Widget _dropdown<T>(String label, T value, List<(T, String)> items, ValueChanged<T> onChanged) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: true,
          value: value,
          items: [for (final (v, text) in items) DropdownMenuItem<T>(value: v, child: Text(text))],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

/// Add-task form (web add modal). Returns the task fields; the page assigns id, done and created.
class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({required this.subjects});
  final List<String> subjects;
  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  final _title = TextEditingController();
  final _due = TextEditingController();
  final _estimate = TextEditingController();
  final _notes = TextEditingController();
  TextEditingController? _subjectCtl;
  String _priority = 'normal';
  String _difficulty = 'normal';
  String _type = 'study';
  bool _important = false;
  bool _custom = false;

  @override
  void dispose() {
    _title.dispose();
    _due.dispose();
    _estimate.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _due.text = _ymd(picked));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return showToast(context, tr('اكتب عنوان المهمة', 'Enter a task title'));
    int estimate = 0;
    if (_estimate.text.trim().isNotEmpty) {
      final v = int.tryParse(_estimate.text.trim());
      if (v == null || v < 1 || v > 1440) {
        return showToast(context, tr('المدة بين 1 و 1440 دقيقة', 'Duration must be between 1 and 1440 minutes'));
      }
      estimate = v;
    }
    Navigator.pop(context, {
      'text': title,
      'subject': (_subjectCtl?.text ?? '').trim(),
      'due': _due.text,
      'priority': _priority,
      'estimate': estimate,
      'difficulty': _difficulty,
      'type': _type,
      'notes': _notes.text.trim(),
      'important': _important,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('إضافة مهمة دراسية جديدة', 'Add a new study task')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              maxLength: 140,
              decoration: InputDecoration(
                labelText: tr('عنوان المهمة', 'Task title'),
                hintText: tr('مثال: مراجعة الفصل الأول', 'e.g. Review chapter one'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Autocomplete<String>(
              optionsBuilder: (v) => widget.subjects.where((s) => s.toLowerCase().contains(v.text.toLowerCase())),
              fieldViewBuilder: (ctx, controller, focusNode, onSubmitted) {
                _subjectCtl = controller;
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLength: 60,
                  decoration: InputDecoration(
                    labelText: tr('المادة الدراسية', 'Subject'),
                    hintText: tr('اسم المادة', 'Subject name'),
                    border: const OutlineInputBorder(),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _due,
              readOnly: true,
              onTap: _pickDate,
              decoration: InputDecoration(
                labelText: tr('تاريخ الاستحقاق', 'Due date'),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => _due.clear()),
                ),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _priority,
              decoration: InputDecoration(labelText: tr('الأولوية', 'Priority'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem(value: 'normal', child: Text(tr('عادية', 'Normal'))),
                DropdownMenuItem(value: 'high', child: Text(tr('مرتفعة', 'High'))),
                DropdownMenuItem(value: 'low', child: Text(tr('منخفضة', 'Low'))),
              ],
              onChanged: (v) => setState(() => _priority = v ?? 'normal'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => setState(() => _custom = !_custom),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(tr('تخصيص المهمة', 'Customize task')),
                Icon(_custom ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
              ]),
            ),
            if (_custom) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _estimate,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr('المدة المتوقعة (دقيقة)', 'Estimated time (minutes)'),
                  hintText: '30',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _difficulty,
                decoration: InputDecoration(labelText: tr('مستوى الصعوبة', 'Difficulty'), border: const OutlineInputBorder()),
                items: [
                  DropdownMenuItem(value: 'normal', child: Text(tr('متوسط', 'Medium'))),
                  DropdownMenuItem(value: 'easy', child: Text(tr('سهل', 'Easy'))),
                  DropdownMenuItem(value: 'hard', child: Text(tr('صعب', 'Hard'))),
                ],
                onChanged: (v) => setState(() => _difficulty = v ?? 'normal'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: InputDecoration(labelText: tr('نوع المهمة', 'Task type'), border: const OutlineInputBorder()),
                items: [
                  DropdownMenuItem(value: 'study', child: Text(tr('مذاكرة', 'Study'))),
                  DropdownMenuItem(value: 'review', child: Text(tr('مراجعة', 'Revision'))),
                  DropdownMenuItem(value: 'assignment', child: Text(tr('واجب', 'Assignment'))),
                  DropdownMenuItem(value: 'exam', child: Text(tr('تحضير اختبار', 'Exam preparation'))),
                  DropdownMenuItem(value: 'research', child: Text(tr('بحث', 'Research'))),
                  DropdownMenuItem(value: 'reading', child: Text(tr('قراءة', 'Reading'))),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'study'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notes,
                maxLines: 3,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: tr('ملاحظات وتفاصيل', 'Notes and details'),
                  hintText: tr('أضف تفاصيل المهمة...', 'Add task details...'),
                  border: const OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _important,
                onChanged: (v) => setState(() => _important = v ?? false),
                title: Text(tr('تمييز كمهمة مهمة', 'Mark as important')),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء', 'Cancel'))),
        FilledButton(onPressed: _save, child: Text(tr('حفظ المهمة', 'Save task'))),
      ],
    );
  }
}

/// Edit dialog (web prompt() sequence): title (required), subject, due date (YYYY-MM-DD or blank).
class _TaskEditDialog extends StatefulWidget {
  const _TaskEditDialog({required this.task});
  final Map<String, dynamic> task;
  @override
  State<_TaskEditDialog> createState() => _TaskEditDialogState();
}

class _TaskEditDialogState extends State<_TaskEditDialog> {
  late final TextEditingController _text = TextEditingController(text: (widget.task['text'] ?? '').toString());
  late final TextEditingController _subject = TextEditingController(text: (widget.task['subject'] ?? '').toString());
  late final TextEditingController _due = TextEditingController(text: (widget.task['due'] ?? '').toString());

  @override
  void dispose() {
    _text.dispose();
    _subject.dispose();
    _due.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return showToast(context, tr('لا يمكن ترك اسم المهمة فارغاً.', 'Task title cannot be empty.'));
    final due = _due.text.trim();
    if (due.isNotEmpty && !_ymdPattern.hasMatch(due)) {
      return showToast(context, tr('صيغة التاريخ غير صحيحة.', 'Invalid date format.'));
    }
    Navigator.pop(context, {'text': text, 'subject': _subject.text.trim(), 'due': due});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('تعديل المهمة', 'Edit task')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _text, decoration: InputDecoration(labelText: tr('اسم المهمة', 'Task title'), border: const OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(controller: _subject, decoration: InputDecoration(labelText: tr('المادة الدراسية', 'Subject'), border: const OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(
            controller: _due,
            decoration: InputDecoration(
              labelText: tr('تاريخ الاستحقاق (YYYY-MM-DD) أو اتركه فارغاً', 'Due date (YYYY-MM-DD), or leave blank'),
              border: const OutlineInputBorder(),
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء', 'Cancel'))),
        FilledButton(onPressed: _save, child: Text(tr('حفظ', 'Save'))),
      ],
    );
  }
}

// ---------------------------------------------------------------- grades

/// Grades page (web routes['study-grades']): grade calculator card, then the records form and list.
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

  @override
  void dispose() {
    _subject.dispose();
    _exam.dispose();
    _score.dispose();
    _total.dispose();
    super.dispose();
  }

  void _save() {
    final subject = _subject.text.trim();
    final exam = _exam.text.trim();
    final score = double.tryParse(_score.text.trim().replaceAll(',', '.'));
    final total = double.tryParse(_total.text.trim().replaceAll(',', '.'));
    if (subject.isEmpty ||
        exam.isEmpty ||
        score == null ||
        total == null ||
        !score.isFinite ||
        !total.isFinite ||
        total <= 0 ||
        score < 0 ||
        score > total) {
      return showToast(
        context,
        tr('أدخل المادة والاختبار ودرجة صحيحة لا تتجاوز الدرجة الكلية.', 'Enter a subject, exam and valid score not exceeding the total.'),
      );
    }
    final s = studyOf(widget.app.db);
    (s['grades'] as List).insert(0, {
      'id': uid(),
      'subject': subject,
      'exam': exam,
      'score': score,
      'total': total,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    if (!(s['subjects'] as List).contains(subject)) (s['subjects'] as List).add(subject);
    widget.app.save();
    _subject.clear();
    _exam.clear();
    _score.clear();
    _total.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final grades = _maps(widget.app.db, 'grades');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // The web title uses t('grade_calculator'), a key missing from its translation tables.
        Text(tr('حاسبة الدرجات', 'Grade calculator'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        const GradeCalculatorCard(),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('سجل الدرجات', 'Grade records'), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              TextField(controller: _subject, decoration: InputDecoration(labelText: tr('المادة الدراسية', 'Subject'), hintText: tr('مثال: الرياضيات', 'e.g. Mathematics'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              TextField(controller: _exam, decoration: InputDecoration(labelText: tr('اسم الاختبار', 'Exam name'), hintText: tr('مثال: الاختبار الأول', 'e.g. First exam'), border: const OutlineInputBorder())),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _score,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: tr('الدرجة التي حصلت عليها', 'Score achieved'), hintText: tr('أدخل الدرجة', 'Enter score'), border: const OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _total,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: tr('الدرجة الكلية', 'Maximum score'), hintText: tr('أدخل الدرجة الكلية', 'Enter maximum score'), border: const OutlineInputBorder()),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              FilledButton(onPressed: _save, child: Text(tr('حفظ الدرجة', 'Save grade'))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (grades.isEmpty)
          EmptyState(tr('لا توجد درجات محفوظة.', 'No saved grades.'))
        else
          for (final g in grades)
            Card(
              child: ListTile(
                title: Text((g['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                  '${g['exam']} · ${((g['score'] as num).toDouble()).toStringAsFixed(2)} / ${((g['total'] as num).toDouble()).toStringAsFixed(2)} · '
                  '${((g['score'] as num).toDouble() / (g['total'] as num).toDouble() * 100).toStringAsFixed(1)}%',
                ),
                trailing: IconButton(
                  tooltip: tr('حذف الدرجة', 'Delete grade'),
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    final ok = await confirmDialog(context, tr('حذف', 'Delete'), tr('حذف سجل الدرجة؟', 'Delete this grade record?'));
                    if (!ok) return;
                    (studyOf(widget.app.db)['grades'] as List).removeWhere((x) => identical(x, g));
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

/// Global study timer (web studyTimerTick, studySaveSession, pauseStudyTimer). It lives outside the page so
/// a running timer keeps counting when the user leaves the page, like the web app's globals.
class StudyTimerController extends ChangeNotifier {
  StudyTimerController._();
  static final StudyTimerController instance = StudyTimerController._();

  AppState? app;
  String mode = 'countdown';
  int countdownTotal = 30 * 60;
  int countdownLeft = 30 * 60;
  int countupElapsed = 0;
  int sessionElapsed = 0; // seconds since the last save
  bool running = false;
  DateTime? _startedAt;
  DateTime _lastTick = DateTime.now();
  Timer? _interval;

  int get shown => mode == 'countdown' ? countdownLeft : countupElapsed;

  void _tick() {
    if (!running) return;
    final now = DateTime.now();
    var delta = now.difference(_lastTick).inSeconds;
    if (delta <= 0) return;
    _lastTick = now;
    if (mode == 'countdown') delta = min(delta, countdownLeft);
    sessionElapsed += delta;
    var completed = false;
    if (mode == 'countdown') {
      countdownLeft = max(0, countdownLeft - delta);
      completed = countdownLeft == 0;
    } else {
      countupElapsed += delta;
    }
    notifyListeners();
    if (completed) {
      _interval?.cancel();
      _interval = null;
      running = false;
      _saveSession();
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
      appMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('انتهى الوقت!', 'Time up!'))));
      notifyListeners();
    }
  }

  /// Returns false when a countdown has no duration to run (web alerts "Enter duration").
  bool start() {
    if (running) return true;
    if (mode == 'countdown') {
      if (countdownLeft <= 0) countdownLeft = countdownTotal;
      if (countdownLeft <= 0) return false;
    }
    running = true;
    _startedAt = DateTime.now();
    _lastTick = DateTime.now();
    _interval ??= Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    notifyListeners();
    return true;
  }

  void pause() {
    if (!running) return;
    _interval?.cancel();
    _interval = null;
    running = false;
    _saveSession();
    notifyListeners();
  }

  void _saveSession() {
    final duration = sessionElapsed;
    if (duration < 5 || app == null) {
      sessionElapsed = 0;
      _startedAt = null;
      return;
    }
    final list = studyOf(app!.db)['sessions'] as List;
    list.insert(0, {
      'id': uid(),
      'startedAt': (_startedAt ?? DateTime.now()).millisecondsSinceEpoch,
      'endedAt': DateTime.now().millisecondsSinceEpoch,
      'duration': duration,
      'mode': mode,
      'date': todayKey(),
    });
    if (list.length > 500) list.removeRange(500, list.length);
    app!.save();
    sessionElapsed = 0;
    _startedAt = null;
  }

  void reset() {
    if (running) pause();
    if (mode == 'countdown') {
      countdownLeft = countdownTotal;
    } else {
      countupElapsed = 0;
    }
    notifyListeners();
  }

  /// Sets the countdown length (web minutes input). Ignored while running, like the web handler.
  void setMinutes(int minutes) {
    if (running || mode != 'countdown') return;
    countdownTotal = minutes * 60;
    countdownLeft = countdownTotal;
    notifyListeners();
  }

  /// Web preset buttons: switch to countdown and set the length. Ignored while running.
  void preset(int minutes) {
    if (running) return;
    mode = 'countdown';
    countdownTotal = minutes * 60;
    countdownLeft = countdownTotal;
    notifyListeners();
  }

  void setMode(String m) {
    mode = m;
    notifyListeners();
  }
}

/// Count-up or countdown study timer (web routes['study-timer']).
class StudyTimerPage extends StatefulWidget {
  const StudyTimerPage({super.key, required this.app});
  final AppState app;
  @override
  State<StudyTimerPage> createState() => _StudyTimerPageState();
}

class _StudyTimerPageState extends State<StudyTimerPage> {
  final StudyTimerController _c = StudyTimerController.instance;
  final TextEditingController _minutes = TextEditingController();
  final FocusNode _minutesFocus = FocusNode();
  final Random _rng = Random();
  Timer? _tipTimer;
  int _tipIndex = 0;
  late String _status = _defaultStatus;

  String get _defaultStatus => tr(
        'الجلسات المكتملة تُحفظ تلقائياً عند الإيقاف.',
        'Completed study time is saved when paused or finished.',
      );

  List<String> get _tips => I18n.ar ? studyTimerTipsAr : studyTimerTipsEn;

  void _pickTip() {
    final n = _tips.length;
    var i = _rng.nextInt(n);
    if (n > 1 && i == _tipIndex) i = (i + 1) % n;
    _tipIndex = i;
  }

  @override
  void initState() {
    super.initState();
    _c.app = widget.app;
    _minutes.text = '${max(1, (_c.countdownTotal / 60).round())}';
    _minutesFocus.addListener(() {
      if (!_minutesFocus.hasFocus) _applyMinutes();
    });
    _pickTip();
    _tipTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(_pickTip);
    });
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    _minutes.dispose();
    _minutesFocus.dispose();
    super.dispose();
  }

  /// Web minutes change handler: accept 1..1440, otherwise restore the current value.
  void _applyMinutes() {
    if (_c.running || _c.mode != 'countdown') return;
    final v = int.tryParse(_minutes.text.trim());
    if (v != null && v >= 1 && v <= 1440) {
      _c.setMinutes(v);
    } else {
      _minutes.text = '${max(1, min(1440, (_c.countdownTotal / 60).round()))}';
    }
  }

  Future<void> _switchMode(String m) async {
    if (_c.running) {
      final ok = await confirmDialog(context, tr('إيقاف؟', 'Stop?'), tr('هل تريد إيقاف المؤقت وحفظ الجلسة؟', 'Stop the timer and save the session?'));
      if (!ok || !mounted) return;
      _c.pause();
    }
    _c.setMode(m);
    setState(() => _status = _defaultStatus);
  }

  Future<void> _setShape(String shape) async {
    if (widget.app.db['preferences'] is! Map) widget.app.db['preferences'] = <String, dynamic>{};
    (widget.app.db['preferences'] as Map)['timerShape'] = shape;
    widget.app.save();
    setState(() {});
  }

  String get _shape {
    final p = widget.app.db['preferences'];
    return (p is Map ? p['timerShape'] : null)?.toString() ?? 'round';
  }

  Size _shapeSize(String shape) => shape == 'pill' ? const Size(280, 150) : const Size(230, 230);

  BoxDecoration _shapeDecoration(String shape, Color primary) {
    final border = Border.all(color: primary, width: shape == 'clock' ? 10 : 4);
    switch (shape) {
      case 'square':
        return BoxDecoration(borderRadius: BorderRadius.circular(18), border: border);
      case 'pill':
        return BoxDecoration(borderRadius: BorderRadius.circular(999), border: border);
      case 'glass':
        return BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: primary.withOpacity(0.08),
          border: Border.all(color: primary.withOpacity(0.35), width: 2),
        );
      case 'clock':
        return BoxDecoration(shape: BoxShape.circle, border: border);
      default:
        return BoxDecoration(shape: BoxShape.circle, border: border);
    }
  }

  @override
  Widget build(BuildContext context) {
    _c.app = widget.app;
    final primary = Theme.of(context).colorScheme.primary;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final shape = _shape;
    final size = _shapeSize(shape);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final countdown = _c.mode == 'countdown';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(tr('مؤقّت الدراسة', 'Study timer'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'countdown', label: Text(tr('تنازلي', 'Countdown'))),
                      ButtonSegment(value: 'countup', label: Text(tr('تصاعدي', 'Countup'))),
                    ],
                    selected: {_c.mode},
                    onSelectionChanged: (s) => _switchMode(s.first),
                  ),
                  if (countdown) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      Text(tr('الدقائق', 'Minutes')),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _minutes,
                          focusNode: _minutesFocus,
                          enabled: !_c.running,
                          keyboardType: TextInputType.number,
                          onSubmitted: (_) => _applyMinutes(),
                          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      for (final v in [15, 25, 45, 60]) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _c.running
                                ? null
                                : () {
                                    _minutes.text = '$v';
                                    _c.preset(v);
                                  },
                            child: Text('$v ${tr('د', 'm')}'),
                          ),
                        ),
                        if (v != 60) const SizedBox(width: 6),
                      ],
                    ]),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    width: size.width,
                    height: size.height,
                    alignment: Alignment.center,
                    decoration: _shapeDecoration(shape, primary),
                    child: Text(
                      studyFormatTime(_c.shown),
                      style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: primary, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    FilledButton(
                      onPressed: () {
                        if (_c.running) return;
                        if (!_c.start()) {
                          showToast(context, tr('أدخل مدة', 'Enter duration'));
                          return;
                        }
                        setState(() => _status = tr('المؤقت يعمل الآن.', 'Timer is running.'));
                      },
                      child: Text(tr('ابدأ', 'Start')),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {
                        _c.pause();
                        setState(() => _status = tr('تم إيقاف المؤقت وحفظ الجلسة.', 'Timer paused and session saved.'));
                      },
                      child: Text(tr('إيقاف', 'Pause')),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        if (countdown) _applyMinutes();
                        _c.reset();
                        setState(() => _status = tr('تمت إعادة ضبط المؤقت.', 'Timer reset.'));
                      },
                      child: Text(tr('إعادة', 'Reset')),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(tr('تخصيص المؤقت', 'Timer appearance'), style: const TextStyle(fontSize: 14)),
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: shape,
                        decoration: InputDecoration(labelText: tr('شكل المؤقت', 'Timer shape'), border: const OutlineInputBorder()),
                        items: [
                          DropdownMenuItem(value: 'round', child: Text(tr('1. دائري ناعم', '1. Soft round'))),
                          DropdownMenuItem(value: 'square', child: Text(tr('2. مربع', '2. Square'))),
                          DropdownMenuItem(value: 'pill', child: Text(tr('3. كبسولة', '3. Pill'))),
                          DropdownMenuItem(value: 'glass', child: Text(tr('4. زجاجي', '4. Glass'))),
                          DropdownMenuItem(value: 'clock', child: Text(tr('5. ساعة دائرية', '5. Clock face'))),
                        ],
                        onChanged: (v) {
                          if (v != null) _setShape(v);
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(_tips[_tipIndex], textAlign: TextAlign.center, style: TextStyle(color: muted)),
                  const SizedBox(height: 8),
                  Text(_status, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ),
            ),
          ],
        );
      },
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

// ---------------------------------------------------------------- grade calculator (web routes['study-grades'])

/// Formats a number the way JavaScript's String(n) does for the web app (50 -> "50", 2.5 -> "2.5").
String _jsNum(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Same thresholds and labels as the web getGrade().
(String, Color) gradeFor(double p) {
  final labels = I18n.ar
      ? ['ممتاز (A)', 'جيد جداً (B)', 'جيد (C)', 'مقبول (D)', 'راسب (F)']
      : ['Excellent (A)', 'Very Good (B)', 'Good (C)', 'Pass (D)', 'Fail (F)'];
  if (p >= 90) return (labels[0], Colors.green);
  if (p >= 80) return (labels[1], Colors.green);
  if (p >= 70) return (labels[2], Colors.orange);
  if (p >= 60) return (labels[3], Colors.orange);
  return (labels[4], Colors.red);
}

class GradeCalculatorCard extends StatefulWidget {
  const GradeCalculatorCard({super.key});
  @override
  State<GradeCalculatorCard> createState() => _GradeCalculatorCardState();
}

class _GradeCalculatorCardState extends State<GradeCalculatorCard> {
  // 0: score + total -> percent, 1: total + percent -> score, 2: score + percent -> total
  int _mode = 0;
  final TextEditingController _a = TextEditingController();
  final TextEditingController _b = TextEditingController();
  String _text = '';
  Color? _color;

  String get _hintA => [tr('المجموع', 'Score'), tr('المجموع الكلي', 'Total'), tr('المجموع', 'Score')][_mode];
  String get _hint => [
        tr('↓ يحسب النسبة %', '↓ Calculates %'),
        tr('↓ يحسب المجموع', '↓ Calculates Score'),
        tr('↓ يحسب المجموع الكلي', '↓ Calculates Total'),
      ][_mode];
  String get _hintB => [tr('المجموع الكلي', 'Total'), tr('النسبة %', 'Percentage %'), tr('النسبة %', 'Percentage %')][_mode];

  void _setMode(int m) {
    setState(() {
      _mode = m;
      _a.clear();
      _b.clear();
      _text = tr('أدخل القيم', 'Enter scores');
      _color = null;
    });
  }

  void _calculate() {
    final rawA = _a.text.trim(), rawB = _b.text.trim();
    final a = double.tryParse(rawA.replaceAll(',', '.'));
    final b = double.tryParse(rawB.replaceAll(',', '.'));
    final invalid = tr('قيمة غير صحيحة', 'Invalid value');
    setState(() {
      if (rawA.isEmpty || rawB.isEmpty || a == null || b == null || !a.isFinite || !b.isFinite) {
        _text = invalid;
        _color = Colors.orange;
        return;
      }
      switch (_mode) {
        case 0:
          // score (a) and total (b)
          if (b <= 0 || a < 0 || a > b) {
            _text = invalid;
            _color = Colors.orange;
            return;
          }
          final p = a / b * 100;
          final g = gradeFor(p);
          _text = '${p.toStringAsFixed(2)}% — ${g.$1}';
          _color = g.$2;
          break;
        case 1:
          // total (a) and percent (b)
          if (a <= 0 || b < 0 || b > 100) {
            _text = invalid;
            _color = Colors.orange;
            return;
          }
          _text = '${tr('المجموع', 'Score')}: ${(b / 100 * a).toStringAsFixed(2)} / ${_jsNum(a)}';
          _color = Colors.green;
          break;
        case 2:
          // score (a) and percent (b)
          if (a < 0 || b <= 0 || b > 100) {
            _text = invalid;
            _color = Colors.orange;
            return;
          }
          _text = '${tr('المجموع الكلي', 'Total')}: ${(a * 100 / b).toStringAsFixed(2)}';
          _color = Colors.green;
          break;
      }
    });
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labels = [
      tr('نسبة', '%'),
      tr('مجموع', 'Score'),
      tr('كلية', 'Total'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('حاسبة الدرجات', 'Grade calculator'), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: [
              for (var i = 0; i < 3; i++) ButtonSegment(value: i, label: Text(labels[i], style: const TextStyle(fontSize: 12))),
            ],
            selected: {_mode},
            onSelectionChanged: (v) => _setMode(v.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _a, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: _hintA, border: const OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _b, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: _hintB, border: const OutlineInputBorder()))),
          ]),
          const SizedBox(height: 8),
          Text(_hint, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _calculate, child: Text(tr('احسب', 'Calculate'))),
          const SizedBox(height: 8),
          Text(_text.isEmpty ? tr('أدخل القيم', 'Enter scores') : _text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _color)),
        ]),
      ),
    );
  }
}
