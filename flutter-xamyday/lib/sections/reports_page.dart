import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/report_data.dart';
import '../core/report_pdf.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Reports (web routes.reports, life-app/index.html 2650).
/// Periods: 7, 30, 90 days, all, custom range. Comparison with the previous period of the same length.
/// Differences from the web app:
///  - water is shown in ml (the Dart water page stores ml; the web report reads the legacy cup counter);
///  - a negative usage change is shown with a minus sign (the web drops it);
///  - the web's quality-profile extras (pro usage indicators) are not shown: the quality profile is excluded.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.app});
  final AppState app;
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String _period = '7';
  DateTime? _customStart;
  DateTime? _customEnd;
  bool _exporting = false;

  Future<void> _pickDate(bool start, ReportData data) async {
    final init = start ? data.start : data.end;
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _customStart = picked;
      } else {
        _customEnd = picked;
      }
    });
  }

  Future<void> _export(ReportData data) async {
    setState(() => _exporting = true);
    try {
      await shareReportPdf(data, I18n.ar);
    } catch (_) {
      if (mounted) showToast(context, tr('تعذر إنشاء ملف PDF', 'Could not create the PDF'));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    final theme = Theme.of(context);
    final tableStyle = (widget.app.db['preferences'] is Map
            ? (widget.app.db['preferences'] as Map)['tableStyle']
            : null)
        ?.toString();
    final tableStriped = tableStyle == 'striped';
    final tableBordered = tableStyle == 'bordered';
    final data = buildReport(
      widget.app.db,
      period: _period,
      customStart: _customStart,
      customEnd: _customEnd,
      ar: ar,
    );
    final cur = data.cur;
    final prev = data.prev;
    final periodText = '${_fmtDate(data.start)} – ${_fmtDate(data.end)}';
    final chartDays = sampleEvery(data.days, 31);
    final chartMax = chartDays.fold<int>(1, (m, d) => (d.tasksDone + d.habitsDone) > m ? d.tasksDone + d.habitsDone : m);
    final tableDays = sampleEvery(data.days, 90);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('التقارير', 'Reports'), style: theme.textTheme.headlineSmall),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _period,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('الفترة الزمنية', 'Reporting period')),
          items: [
            DropdownMenuItem(value: '7', child: Text(tr('آخر 7 أيام', 'Last 7 days'))),
            DropdownMenuItem(value: '30', child: Text(tr('آخر 30 يوماً', 'Last 30 days'))),
            DropdownMenuItem(value: '90', child: Text(tr('آخر 90 يوماً', 'Last 90 days'))),
            DropdownMenuItem(value: 'all', child: Text(tr('كل الفترة', 'All time'))),
            DropdownMenuItem(value: 'custom', child: Text(tr('فترة مخصصة', 'Custom range'))),
          ],
          onChanged: (v) => setState(() => _period = v ?? '7'),
        ),
        if (_period == 'custom') ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(true, data),
                child: Text('${tr('من', 'From')}: ${_fmtDate(data.start)}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(false, data),
                child: Text('${tr('إلى', 'To')}: ${_fmtDate(data.end)}'),
              ),
            ),
          ]),
        ],
        const SizedBox(height: 14),
        _section(tr('ملخص الفترة', 'Period summary') + ' · $periodText'),
        _statRow([
          _stat(tr('المهام المنجزة', 'Tasks done'), '${cur.tasks}'),
          _stat(tr('العادات المنجزة', 'Habits done'), '${cur.habits}'),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('الماء (ml)', 'Water (ml)'), '${cur.water}'),
          _stat(tr('متوسط النوم', 'Sleep average'), '${cur.sleepAvg.toStringAsFixed(1)} ${tr('س', 'h')} (${cur.sleepDays} ${tr('أيام مسجلة', 'recorded days')})'),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('دقائق التمارين', 'Exercise minutes'), '${cur.exercise} ${tr('د', 'm')}'),
          _stat(tr('وقت استخدام التطبيق', 'App usage time'), durationLabel(cur.usage, ar)),
        ]),
        if (data.showCompare) ...[
          _section(tr('مقارنة بالفترة السابقة المماثلة', 'Compared with the previous matching period')),
          _statRow([
            _cmpStat(tr('المهام المنجزة', 'Tasks done'), cur.tasks.toDouble(), prev.tasks.toDouble(), (v) => _num(v, 0)),
            _cmpStat(tr('العادات المنجزة', 'Habits done'), cur.habits.toDouble(), prev.habits.toDouble(), (v) => _num(v, 0)),
          ]),
          const SizedBox(height: 10),
          _statRow([
            _cmpStat(tr('الماء (ml)', 'Water (ml)'), cur.water.toDouble(), prev.water.toDouble(), (v) => _num(v, 0)),
            _cmpStat(tr('متوسط النوم', 'Sleep average'), cur.sleepAvg, prev.sleepAvg, (v) => _num(v, 1)),
          ]),
          const SizedBox(height: 10),
          _statRow([
            _cmpStat(tr('دقائق التمارين', 'Exercise minutes'), cur.exercise.toDouble(), prev.exercise.toDouble(), (v) => _num(v, 0)),
            _cmpStat(tr('وقت استخدام التطبيق', 'App usage time'), cur.usage.toDouble(), prev.usage.toDouble(),
                (v) => durationLabel(v.abs().round(), ar)),
          ]),
        ],
        _section(tr('النشاط خلال الفترة', 'Activity during period')),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in chartDays)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        height: ((d.tasksDone + d.habitsDone) / chartMax * 110).clamp(0, 110).toDouble(),
                        decoration: BoxDecoration(color: theme.colorScheme.primary, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(height: 4),
                      Text(d.shortDate, style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text('${tr('المهام', 'Tasks')} + ${tr('العادات', 'Habits')}', style: theme.textTheme.bodySmall),
        _section(tr('الحياة', 'Life Organizing')),
        _statRow([
          _stat(tr('المهام المنجزة', 'Tasks done'), '${cur.tasks}'),
          _stat(tr('إجمالي المهام', 'Total tasks'), '${data.totalTasks}'),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('العادات المنجزة', 'Habits done'), '${cur.habits}'),
          _stat(tr('إجمالي العادات', 'Total habits'), '${data.totalHabits}'),
        ]),
        _section(tr('الصحة', 'Health')),
        _statRow([
          _stat(tr('الماء (ml)', 'Water (ml)'), '${cur.water}'),
          _stat(tr('متوسط النوم', 'Sleep average'), '${cur.sleepAvg.toStringAsFixed(1)} ${tr('س', 'h')}'),
        ]),
        const SizedBox(height: 10),
        _statRow([
          _stat(tr('دقائق التمارين', 'Exercise minutes'), '${cur.exercise} ${tr('د', 'm')}'),
          _stat(tr('آخر وزن', 'Last weight'),
              data.lastWeightKg == null ? '—' : '${data.lastWeightKg!.toStringAsFixed(1)} ${tr('كغ', 'kg')}'),
        ]),
        _section(tr('التفاصيل اليومية', 'Daily Details')),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: DataTable(
              columnSpacing: 16,
              border: TableBorder.all(
                color: tableBordered
                    ? const Color(0xFFD4DCEC)
                    : (theme.brightness == Brightness.dark ? const Color(0x338CC3FF) : const Color(0xFFE5EAF3)),
                width: tableBordered ? 2 : 1,
              ),
              columns: [
                DataColumn(label: Text(tr('اليوم', 'Day'))),
                DataColumn(label: Text(tr('المهام', 'Tasks'))),
                DataColumn(label: Text(tr('العادات', 'Habits'))),
                DataColumn(label: Text(tr('الماء (ml)', 'Water (ml)'))),
                DataColumn(label: Text(tr('النوم', 'Sleep'))),
                DataColumn(label: Text(tr('التمارين', 'Exercise'))),
              ],
              rows: [
                for (final e in tableDays.asMap().entries)
                  DataRow(
                    // Web .report-table.striped: even rows (nth-child(even), 1-based) are shaded.
                    color: tableStriped && e.key.isOdd
                        ? WidgetStatePropertyAll(theme.brightness == Brightness.dark
                            ? const Color(0x2E4276CD)
                            : const Color(0xFFFAFBFE))
                        : null,
                    cells: [
                    DataCell(Text('${e.value.label}\n${e.value.shortDate}')),
                    DataCell(Text('${e.value.tasksDone}')),
                    DataCell(Text('${e.value.habitsDone}')),
                    DataCell(Text('${e.value.water}')),
                    DataCell(Text(e.value.sleep > 0 ? '${_num(e.value.sleep, 1)} ${tr('س', 'h')}' : '—')),
                    DataCell(Text('${e.value.exerciseMin} ${tr('د', 'm')}')),
                  ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            'ملاحظة: تُحتسب المهام بتاريخ إكمالها المحفوظ. المهام القديمة التي لا تملك تاريخ إكمال لا تُنسب إلى فترة محددة. سجل العادات يحتفظ بتاريخ آخر إنجاز فقط، لذلك لا يمكن استعادة إنجازاتها التاريخية غير المحفوظة.',
            'Note: Tasks are counted by their saved completion date. Legacy tasks without a completion timestamp are not assigned to a period. Habit data stores only the latest completion date, so earlier unrecorded completions cannot be reconstructed.',
          ),
          style: theme.textTheme.bodySmall,
        ),
        if (data.legacyTasks > 0)
          Text(
            '${tr('مهام مكتملة قديمة بلا تاريخ إكمال', 'Legacy completed tasks without completion dates')}: ${data.legacyTasks}',
            style: theme.textTheme.bodySmall,
          ),
        if (data.sampledDays)
          Text(
            tr('تم تقليل صفوف الجدول للفترات الطويلة لسهولة القراءة.', 'Daily rows are sampled for long periods to keep the report readable.'),
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _exporting ? null : () => _export(data),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(tr('تحميل PDF', 'Download PDF')),
        ),
      ],
    );
  }

  static String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _num(double v, int decimals) => v.toStringAsFixed(decimals);

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }

  Widget _statRow(List<Widget> children) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(const SizedBox(width: 10));
      out.add(Expanded(child: children[i]));
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }

  Widget _stat(String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        ]),
      ),
    );
  }

  /// Web compareValue(): current value, then "Previous: x · Change: +y / -y".
  /// The sign is shown for both directions (the web drops it for durations).
  Widget _cmpStat(String label, double cur, double prev, String Function(double) fmt) {
    final diff = cur - prev;
    final sign = diff > 0 ? '+' : (diff < 0 ? '-' : '');
    final delta = diff == 0 ? '0' : '$sign${fmt(diff.abs())}';
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(fmt(cur), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('${tr('السابق', 'Previous')}: ${fmt(prev)} · ${tr('التغير', 'Change')}: $delta',
              style: theme.textTheme.bodySmall),
        ]),
      ),
    );
  }
}
