import 'package:flutter/material.dart';

import '../core/clock.dart';
import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'health_page.dart' show tr, healthDayKey, waterUnitText;

/// Home dashboard, ported from the web's routes.home: hero with task ring and totals, seven control-panel
/// cards, a progress-levels panel with an insight line, and the footer.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.app, required this.onOpen});
  final AppState app;
  final void Function(String) onOpen;

  static const _weekdaysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _monthsAr = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  static const _monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  // Tone colours from the web's .tone-* classes.
  static const _blue = Color(0xFF5C9CFF);
  static const _cyan = Color(0xFF28C9D9);
  static const _green = Color(0xFF32C99A);
  static const _violet = Color(0xFFA28AFF);
  static const _amber = Color(0xFFF3B65F);
  static const _pink = Color(0xFFF18CB7);

  static int _pct(num a, num b) => b == 0 ? 0 : (a / b * 100).round();

  static List<Map> _list(Map<String, dynamic> db, String key) => ((db[key] as List?) ?? const []).whereType<Map>().toList();

  /// Web greeting bands: 5–12, 12–17, 17–21, otherwise the night greeting.
  static String _greeting(int hour) {
    if (hour >= 5 && hour < 12) return tr('صباح الخير', 'Good morning');
    if (hour >= 12 && hour < 17) return tr('نهارك سعيد', 'Have a nice day');
    if (hour >= 17 && hour < 21) return tr('مساء الخير', 'Good evening');
    return tr('مساء هادئ', 'Have a peaceful evening');
  }

  /// Web hero date: arDate(getDisplayNow()). 'auto' gives the long form with a two-digit day;
  /// dmy, mdy and ymd give the numeric forms of the date-format setting.
  static String _dateLabel(DateTime d) {
    if (dateFormatPref != 'auto') return formatDateOnly(d);
    final day = d.day.toString().padLeft(2, '0');
    if (I18n.ar) return '${_weekdaysAr[d.weekday - 1]}، $day ${_monthsAr[d.month - 1]} ${d.year}';
    return '${_weekdaysEn[d.weekday - 1]}, $day ${_monthsEn[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final db = app.db;
    // Application clock (web getDisplayNow): greeting and date follow the clock settings.
    final now = displayNow(db);
    final tasks = _list(db, 'tasks');
    final habits = _list(db, 'habits');
    final notes = _list(db, 'notes');
    final goals = _list(db, 'goals');
    final pdfs = _list(db, 'pdfs');
    final html = db['html'] is Map ? db['html'] as Map : const <dynamic, dynamic>{};
    final projects = ((html['projects'] as List?) ?? const []).whereType<Map>().toList();
    final study = (db['study'] is Map ? (db['study'] as Map)['tasks'] as List? : null) ?? const [];
    final studyTasks = study.whereType<Map>().toList();

    final done = tasks.where((t) => t['done'] == true).length;
    final open = (tasks.length - done).clamp(0, tasks.length).toInt();
    final habitDone = habits.where((h) => h['done'] == true).length;
    final goalDone = goals.where((g) => g['done'] == true).length;
    final studyDone = studyTasks.where((t) => t['done'] == true).length;
    final taskPct = _pct(done, tasks.length);
    final habitPct = _pct(habitDone, habits.length);
    final studyPct = _pct(studyDone, studyTasks.length);
    final goalPct = _pct(goalDone, goals.length);

    // Water: the active water page stores ml per health day (waterDaily); the card shows that value.
    final waterDaily = db['waterDaily'] is Map ? db['waterDaily'] as Map : const <dynamic, dynamic>{};
    final rec = waterDaily[healthDayKey(db)];
    final intake = (rec is Map && rec['intakeMl'] is num) ? (rec['intakeMl'] as num).toDouble() : 0.0;
    final goalMl = db['waterGoalMl'] is num ? (db['waterGoalMl'] as num).toDouble() : 2000.0;
    final unit = ((db['preferences'] is Map ? (db['preferences'] as Map)['healthWaterUnit'] : null) ?? 'ml').toString();

    final cards = <_HomeCard>[
      _HomeCard(
        icon: '◈',
        tone: _blue,
        label: tr('تنظيم الحياة', 'Life organizing'),
        value: '$done',
        suffix: '/${tasks.length}',
        detail: tr('مهام منجزة', 'tasks completed'),
        pct: taskPct,
        route: 'life_organizing',
      ),
      _HomeCard(
        icon: '✧',
        tone: _cyan,
        label: tr('الصحة والعافية', 'Health & wellness'),
        value: waterUnitText(intake, unit),
        detail: tr('ماء اليوم من ${waterUnitText(goalMl, unit)}', 'water today of ${waterUnitText(goalMl, unit)}'),
        pct: goalMl <= 0 ? 0 : (intake / goalMl * 100).clamp(0, 100).round(),
        route: 'health_dashboard',
      ),
      _HomeCard(
        icon: '⌘',
        tone: _violet,
        label: tr('الدراسة والتعلّم', 'Study & learning'),
        value: '$studyDone',
        suffix: '/${studyTasks.length}',
        detail: tr('مهام دراسية مكتملة', 'study tasks completed'),
        pct: studyPct,
        route: 'study_dashboard',
      ),
      _HomeCard(
        icon: '▤',
        tone: _amber,
        label: tr('مركز الملاحظات', 'Notes hub'),
        value: '${notes.length}',
        detail: tr('ملاحظة محفوظة', 'saved notes'),
        pct: (notes.length * 10).clamp(0, 100).toInt(),
        route: 'notes',
      ),
      _HomeCard(
        icon: '◎',
        tone: _pink,
        label: tr('الأهداف الشخصية', 'Personal goals'),
        value: '${goals.length}',
        detail: tr('هدف في مسارك', 'goals in your journey'),
        pct: goalPct,
        route: 'goals',
      ),
      _HomeCard(
        icon: '▧',
        tone: _blue,
        label: tr('التقارير والملفات', 'Reports & files'),
        value: '${pdfs.length}',
        detail: tr('ملفات PDF', 'PDF files'),
        pct: (pdfs.length * 10).clamp(0, 100).toInt(),
        route: 'reports',
      ),
      _HomeCard(
        icon: '⌘',
        tone: _cyan,
        label: tr('مختبر المشاريع', 'Project lab'),
        value: '${projects.length}',
        detail: tr('مشروع محفوظ', 'saved projects'),
        pct: (projects.length * 10).clamp(0, 100).toInt(),
        route: 'html_projects',
      ),
    ];

    final progress = [
      (tr('إنجاز المهام', 'Task completion'), taskPct, _blue),
      (tr('الالتزام بالعادات', 'Habit consistency'), habitPct, _cyan),
      (tr('التقدم الدراسي', 'Study progress'), studyPct, _violet),
      (tr('تحقيق الأهداف', 'Goal achievement'), goalPct, _green),
    ];

    final insight = tasks.isNotEmpty
        ? (I18n.ar
            ? 'أنجزت $done من ${tasks.length} مهمة. ${open > 0 ? 'اختر مهمة واحدة متبقية وابدأ بها.' : 'أحسنت! لا توجد مهام مفتوحة في هذا القسم.'}'
            : "You've completed $done of ${tasks.length} tasks. ${open > 0 ? 'Pick one remaining task and get started.' : 'Great work—there are no open tasks in this section.'}")
        : tr('أضف أول مهمة لتبدأ لوحة التحكم بعرض تقدمك الحقيقي.', 'Add your first task to start tracking real progress here.');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _hero(context, now, taskPct, done, tasks.length, open, tasks.length, habits.length, goals.length, notes.length),
        const SizedBox(height: 20),
        _sectionTitle(context, 'LIVE DATA / 01', tr('مراكزك الرئيسية', 'Your control panels'), tr('بيانات من التطبيق', 'APP CONNECTED DATA')),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.25,
          children: [for (final c in cards) _cardTile(context, c)],
        ),
        const SizedBox(height: 20),
        _sectionTitle(context, 'ANALYTICS / 02', tr('مؤشرات الأداء', 'Performance analytics'), tr('الحالة الحالية', 'CURRENT STATE')),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('◌', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('مستوى التقدم', 'Progress levels'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(tr('نظرة لحظية على نشاطك', 'A live snapshot of your activity'), style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
                const Chip(label: Text('LIVE')),
              ]),
              const SizedBox(height: 12),
              for (final (label, value, color) in progress) ...[
                Row(children: [
                  Expanded(child: Text(label)),
                  Text('$value%', style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: LinearProgressIndicator(value: value / 100, minHeight: 8, color: color, backgroundColor: color.withOpacity(0.15)),
                ),
                const SizedBox(height: 10),
              ],
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: _blue.withOpacity(0.08)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('✦ '),
                  Expanded(child: Text(insight)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Column(children: [
            Text('ML·', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(tr('مساحة شخصية ذكية', 'YOUR PERSONAL INTELLIGENCE SPACE'), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(tr('متصل بالأقسام', 'SECTIONS LINKED'), style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context, DateTime now, int taskPct, int done, int taskTotal, int open, int tasksLen, int habitsLen, int goalsLen, int notesLen) {
    final muted = const Color(0xFFC4D5F3);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFF69B3FF).withOpacity(0.28)),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF070D1C), Color(0xFF0B1630), Color(0xFF101F3D)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: Colors.white.withOpacity(0.08)),
            child: Text('● ${tr('النظام يعمل', 'SYSTEM ONLINE')}', style: const TextStyle(fontSize: 11, color: Color(0xFF8DEAFF))),
          ),
          const Spacer(),
          Text(_dateLabel(now), style: TextStyle(fontSize: 11, color: muted)),
        ]),
        const SizedBox(height: 14),
        const Text('XAMIYDAY / PERSONAL COMMAND CENTER', style: TextStyle(fontSize: 9, letterSpacing: 2, color: Color(0xFF79E5FF), fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(_greeting(now.hour), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
        Text(
          tr('هذه مساحتك. اصنع يومك.', 'Your life, in clear focus.'),
          style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: muted),
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            'لوحة واحدة تجمع مؤشراتك الفعلية من أقسام التطبيق، لتعرف أين تقف وما الخطوة التالية.',
            'One intelligent overview of your real app data, so you can see where you stand and what to do next.',
          ),
          style: TextStyle(fontSize: 12, height: 1.6, color: muted),
        ),
        const SizedBox(height: 14),
        Row(children: [
          FilledButton(
            onPressed: () => onOpen('life_organizing'),
            child: Text('${tr('ابدأ بالمهام', 'Go to tasks')} ↗'),
          ),
          const SizedBox(width: 10),
          Text('◉ ${tr('بياناتك المحلية', 'YOUR WORKSPACE')}', style: TextStyle(fontSize: 10, color: muted)),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          SizedBox(
            width: 104,
            height: 104,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(value: taskPct / 100, strokeWidth: 8, color: const Color(0xFF62DCFF), backgroundColor: Colors.white12),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$taskPct%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                Text(tr('إنجاز المهام', 'TASK PROGRESS'), style: TextStyle(fontSize: 8, color: muted)),
              ]),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('مؤشر اليوم', 'TODAY INDEX'), style: TextStyle(fontSize: 10, color: muted)),
              Text('$done ${tr('من', 'of')} $taskTotal', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              Text('$open ${tr('مهمة متبقية', 'tasks remaining')}', style: TextStyle(fontSize: 11, color: muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          for (final (value, label) in [
            (tasksLen, tr('إجمالي المهام', 'TOTAL TASKS')),
            (habitsLen, tr('العادات', 'HABITS')),
            (goalsLen, tr('الأهداف', 'GOALS')),
            (notesLen, tr('الملاحظات', 'NOTES')),
          ]) ...[
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.14)),
                ),
                child: Column(children: [
                  Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF8DEAFF))),
                  Text(label, style: TextStyle(fontSize: 8, color: muted), textAlign: TextAlign.center),
                ]),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ]),
      ]),
    );
  }

  Widget _sectionTitle(BuildContext context, String kicker, String title, String caption) {
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kicker, style: const TextStyle(fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w800, color: Color(0xFF5C9CFF))),
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ]),
      ),
      Text(caption, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  Widget _cardTile(BuildContext context, _HomeCard c) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(c.route),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: c.tone.withOpacity(0.12)),
                child: Text(c.icon, style: TextStyle(color: c.tone, fontSize: 14)),
              ),
              const Spacer(),
              Text('↗', style: TextStyle(color: c.tone)),
            ]),
            const SizedBox(height: 8),
            Text(c.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            RichText(
              text: TextSpan(
                style: DefaultTextStyle.of(context).style.copyWith(color: Theme.of(context).colorScheme.onSurface),
                children: [
                  TextSpan(text: c.value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  if (c.suffix != null) TextSpan(text: c.suffix ?? '', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            Text(c.detail, style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            const Spacer(),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: LinearProgressIndicator(value: c.pct / 100, minHeight: 4, color: c.tone, backgroundColor: c.tone.withOpacity(0.15)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HomeCard {
  const _HomeCard({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    this.suffix,
    required this.detail,
    required this.pct,
    required this.route,
  });
  final String icon;
  final Color tone;
  final String label;
  final String value;
  final String? suffix;
  final String detail;
  final int pct;
  final String route;
}
