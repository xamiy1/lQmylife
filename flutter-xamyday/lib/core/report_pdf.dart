// PDF export of the report (web: html2pdf of #reportContent, with a print fallback).
// Uses the same ReportData as the Reports screen. Arabic uses Noto Naskh Arabic, English uses
// Noto Sans. The fonts are bundled in assets/fonts (SIL Open Font License), so the PDF builds offline.
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'report_data.dart';
import 'util.dart';

Future<void> shareReportPdf(ReportData data, bool ar) async {
  final bytes = await buildReportPdf(data, ar);
  await Printing.sharePdf(bytes: bytes, filename: 'xamyday-report-${todayKey()}.pdf');
}

String _fmt(DateTime d) => formatDateOnly(d);

Future<pw.Font> _bundledFont(String file) async {
  final data = await rootBundle.load('assets/fonts/$file');
  return pw.Font.ttf(data);
}

Future<Uint8List> buildReportPdf(ReportData data, bool ar) async {
  final regular = await _bundledFont(ar ? 'NotoNaskhArabic-Regular.ttf' : 'NotoSans-Regular.ttf');
  final bold = await _bundledFont(ar ? 'NotoNaskhArabic-Bold.ttf' : 'NotoSans-Bold.ttf');
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));

  String t(String a, String e) => ar ? a : e;
  final cur = data.cur;
  final prev = data.prev;
  final periodText = '${_fmt(data.start)} – ${_fmt(data.end)}';

  pw.Widget heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(text, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget kv(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(label, style: const pw.TextStyle(fontSize: 11))),
          pw.Text(value, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        ]),
      );

  String usage(int sec) => durationLabel(sec, ar);

  final comparisonRows = data.showCompare
      ? [
          heading(t('مقارنة بالفترة السابقة المماثلة', 'Compared with the previous matching period')),
          kv('${t('المهام المنجزة', 'Tasks done')}', '${cur.tasks}  (${t('السابق', 'Previous')}: ${prev.tasks})'),
          kv('${t('العادات المنجزة', 'Habits done')}', '${cur.habits}  (${t('السابق', 'Previous')}: ${prev.habits})'),
          kv('${t('الماء (ml)', 'Water (ml)')}', '${cur.water}  (${t('السابق', 'Previous')}: ${prev.water})'),
          kv('${t('متوسط النوم', 'Sleep average')}',
              '${cur.sleepAvg.toStringAsFixed(1)}  (${t('السابق', 'Previous')}: ${prev.sleepAvg.toStringAsFixed(1)})'),
          kv('${t('دقائق التمارين', 'Exercise minutes')}', '${cur.exercise}  (${t('السابق', 'Previous')}: ${prev.exercise})'),
          kv('${t('وقت استخدام التطبيق', 'App usage time')}', '${usage(cur.usage)}  (${t('السابق', 'Previous')}: ${usage(prev.usage)})'),
        ]
      : <pw.Widget>[];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      build: (context) => [
        pw.Text(t('التقرير', 'Report'), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(periodText, style: const pw.TextStyle(fontSize: 11)),
        heading(t('ملخص الفترة', 'Period summary')),
        kv(t('المهام المنجزة', 'Tasks done'), '${cur.tasks}'),
        kv(t('العادات المنجزة', 'Habits done'), '${cur.habits}'),
        kv(t('الماء (ml)', 'Water (ml)'), '${cur.water}'),
        kv(t('متوسط النوم', 'Sleep average'),
            '${cur.sleepAvg.toStringAsFixed(1)} ${t('س', 'h')} (${cur.sleepDays} ${t('أيام مسجلة', 'recorded days')})'),
        kv(t('دقائق التمارين', 'Exercise minutes'), '${cur.exercise} ${t('د', 'm')}'),
        kv(t('وقت استخدام التطبيق', 'App usage time'), usage(cur.usage)),
        ...comparisonRows,
        heading(t('الحياة', 'Life Organizing')),
        kv(t('المهام المنجزة', 'Tasks done'), '${cur.tasks}'),
        kv(t('إجمالي المهام', 'Total tasks'), '${data.totalTasks}'),
        kv(t('العادات المنجزة', 'Habits done'), '${cur.habits}'),
        kv(t('إجمالي العادات', 'Total habits'), '${data.totalHabits}'),
        heading(t('الصحة', 'Health')),
        kv(t('الماء (ml)', 'Water (ml)'), '${cur.water}'),
        kv(t('متوسط النوم', 'Sleep average'), '${cur.sleepAvg.toStringAsFixed(1)} ${t('س', 'h')}'),
        kv(t('دقائق التمارين', 'Exercise minutes'), '${cur.exercise} ${t('د', 'm')}'),
        kv(t('آخر وزن', 'Last weight'),
            data.lastWeightKg == null ? '—' : '${data.lastWeightKg!.toStringAsFixed(1)} ${t('كغ', 'kg')}'),
        heading(t('التفاصيل اليومية', 'Daily Details')),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headers: [
            t('اليوم', 'Day'),
            t('المهام', 'Tasks'),
            t('العادات', 'Habits'),
            t('الماء (ml)', 'Water (ml)'),
            t('النوم', 'Sleep'),
            t('التمارين', 'Exercise'),
          ],
          data: [
            for (final d in sampleEvery(data.days, 90))
              [
                '${d.label} ${d.shortDate}',
                '${d.tasksDone}',
                '${d.habitsDone}',
                '${d.water}',
                d.sleep > 0 ? '${d.sleep.toStringAsFixed(1)} ${t('س', 'h')}' : '—',
                '${d.exerciseMin} ${t('د', 'm')}',
              ],
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          t(
            'ملاحظة: تُحتسب المهام بتاريخ إكمالها المحفوظ. المهام القديمة التي لا تملك تاريخ إكمال لا تُنسب إلى فترة محددة. سجل العادات يحتفظ بتاريخ آخر إنجاز فقط، لذلك لا يمكن استعادة إنجازاتها التاريخية غير المحفوظة.',
            'Note: Tasks are counted by their saved completion date. Legacy tasks without a completion timestamp are not assigned to a period. Habit data stores only the latest completion date, so earlier unrecorded completions cannot be reconstructed.',
          ),
          style: const pw.TextStyle(fontSize: 8),
        ),
      ],
    ),
  );
  return doc.save();
}
