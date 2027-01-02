// Life organizing overview, ported from the web routes['life-organizing'] (the last definition wins).
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../core/appearance.dart';
import '../core/ui_kit.dart';

const _weekdaysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

const _monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _monthsShortEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

// Web toLocaleDateString({month:'short', day:'numeric'}) for the upcoming list.
String _shortDate(int ms, bool ar) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return ar ? '${d.day} ${_monthsAr[d.month - 1]}' : '${_monthsShortEn[d.month - 1]} ${d.day}';
}

// Web toLocaleDateString({weekday:'long', year:'numeric', month:'long', day:'numeric'}).
num _num(dynamic v) => num.tryParse((v ?? 0).toString()) ?? 0;

class LifeOrganizingPage extends StatelessWidget {
  const LifeOrganizingPage({super.key, required this.app, this.onOpen});
  final AppState app;

  /// Opens another page (web navigate()). Buttons for tasks, notes, habits and goals use it.
  final void Function(String)? onOpen;

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    final db = app.db;
    final tasks = listOf(db, 'tasks');
    final habits = listOf(db, 'habits');
    final goals = listOf(db, 'goals');
    final notes = listOf(db, 'notes');
    final achievements = listOf(db, 'lifeAchievements');
    final today = todayKey();

    final done = tasks.where((t) => t['done'] == true).length;
    final open = max(0, tasks.length - done);
    final pct = tasks.isEmpty ? 0 : (done / tasks.length * 100).round();
    final completedHabits = habits.where((h) => h['lastDone'] == today || h['done'] == true).length;
    final completedGoals =
        goals.where((g) => g['done'] == true || _num(g['progress']) >= 100).length;
    // Same rule as the web (priority === 'high'). The web's priority keys are ui/un/ni/nn,
    // so this count is 0 there too. Kept identical on purpose; see docs/port-inventory.md.
    final highPriority = tasks
        .where((t) => t['done'] != true && (t['priority'] ?? '').toString().toLowerCase() == 'high')
        .length;
    final upcoming = tasks.where((t) => t['done'] != true && _num(t['dueAt']) > 0).toList()
      ..sort((a, b) => _num(a['dueAt']).compareTo(_num(b['dueAt'])));
    final upcomingTop = upcoming.take(3).toList();
    final recentNotes = notes.take(3).toList();

    final now = DateTime.now();
    final weekday = (ar ? _weekdaysAr : _weekdaysEn)[now.weekday - 1];
    final monthName = (ar ? _monthsAr : _monthsEn)[now.month - 1];
    final dateText = ar
        ? '$weekday، ${now.day} $monthName ${now.year}'
        : '$weekday, $monthName ${now.day}, ${now.year}';

    final colors = titleColors(db);
    final scheme = Theme.of(context).colorScheme;

    Widget panel(String title, String desc, Widget child) => SoftCard(
          tint: scheme.primary,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text(desc, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            child,
          ]),
        );

    return ResponsiveBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          SlideFadeIn(
            index: 0,
            child: GradientHeader(
              title: I18n.t('life_overview_title'),
              subtitle: '${I18n.t('life_overview_desc')} · $dateText',
              icon: Icons.dashboard_rounded,
              colors: colors,
              trailing: Column(children: [
                Text('$pct%', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                Text(I18n.t('life_task_progress'), style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          SlideFadeIn(
            index: 1,
            child: LayoutBuilder(builder: (context, c) {
              final cols = gridColumnsFor(c.maxWidth, min: 2);
              final stats = [
                _Stat(label: I18n.t('life_total_tasks'), value: '${tasks.length}', detail: '$done ${I18n.t('life_completed')}', tone: scheme.primary),
                _Stat(label: I18n.t('life_habits'), value: '${habits.length}', detail: '$completedHabits ${I18n.t('life_done_today')}', tone: const Color(0xFF28C9D9)),
                _Stat(label: I18n.t('life_goals'), value: '${goals.length}', detail: '$completedGoals ${I18n.t('life_completed')}', tone: const Color(0xFF32C99A)),
                _Stat(label: I18n.t('life_notes'), value: '${notes.length}', detail: I18n.t('life_saved_items'), tone: const Color(0xFFF3B65F)),
                _Stat(label: I18n.t('life_achievements'), value: '${achievements.length}', detail: I18n.t('life_recorded'), tone: const Color(0xFFA28AFF)),
                _Stat(label: I18n.t('life_high_priority'), value: '$highPriority', detail: I18n.t('life_need_attention'), tone: const Color(0xFFF18CB7)),
              ];
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: cols,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: cols >= 3 ? 1.7 : 1.45,
                children: stats,
              );
            }),
          ),
          const SizedBox(height: 14),
          SlideFadeIn(
            index: 2,
            child: panel(
              I18n.t('life_task_status'),
              I18n.t('life_task_status_desc'),
              Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: pct / 100),
                    duration: Motion.slow,
                    curve: Motion.curve,
                    builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 10),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('${I18n.t('life_completed')}: $done', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${I18n.t('life_remaining')}: $open', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          SlideFadeIn(
            index: 3,
            child: panel(
              I18n.t('life_upcoming'),
              I18n.t('life_upcoming_desc'),
              upcomingTop.isEmpty
                  ? Text(I18n.t('life_no_upcoming'))
                  : Column(children: [
                      for (final t in upcomingTop)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Icon(Icons.schedule_rounded, color: scheme.primary, size: 20),
                          title: Text((t['title'] ?? '').toString().isEmpty
                              ? I18n.t('life_untitled')
                              : t['title'].toString()),
                          trailing: Text(_shortDate(_num(t['dueAt']).toInt(), ar)),
                        ),
                    ]),
            ),
          ),
          const SizedBox(height: 14),
          SlideFadeIn(
            index: 4,
            child: panel(
              I18n.t('life_recent_notes'),
              I18n.t('life_recent_notes_desc'),
              recentNotes.isEmpty
                  ? Text(I18n.t('life_no_notes'))
                  : Column(children: [
                      for (final n in recentNotes)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Icon(Icons.sticky_note_2_outlined, color: scheme.primary, size: 20),
                          title: Text(_noteText(n)),
                        ),
                    ]),
            ),
          ),
          const SizedBox(height: 18),
          if (onOpen != null)
            SlideFadeIn(
              index: 5,
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.icon(
                  onPressed: () => onOpen!('tasks'),
                  icon: const Icon(Icons.add_task_rounded, size: 18),
                  label: Text(I18n.t('tasks')),
                ),
                OutlinedButton(onPressed: () => onOpen!('notes'), child: Text(I18n.t('notes'))),
                OutlinedButton(onPressed: () => onOpen!('habits'), child: Text(I18n.t('habits'))),
                OutlinedButton(onPressed: () => onOpen!('goals'), child: Text(I18n.t('goals'))),
              ]),
            ),
          const SizedBox(height: 16),
          Text(I18n.t('life_footer'), style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// Web: (x.body || x.title || '').slice(0, 90) || 'Note'.
String _noteText(Map<String, dynamic> n) {
  final raw = (n['body'] ?? '').toString();
  final text = raw.isNotEmpty ? raw : (n['title'] ?? '').toString();
  final cut = text.length > 90 ? text.substring(0, 90) : text;
  return cut.isEmpty ? I18n.t('life_note') : cut;
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.detail, this.tone});
  final String label;
  final String value;
  final String detail;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = tone ?? Theme.of(context).colorScheme.primary;
    return SoftCard(
      tint: c,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: c)),
          Text(detail, style: const TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
