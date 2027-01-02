// Life organizing overview, ported from the web routes['life-organizing'] (the last definition wins).
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';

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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('life_overview_title'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(I18n.t('life_overview_desc')),
                      const SizedBox(height: 6),
                      Text(dateText, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  children: [
                    Text('$pct%', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                    Text(I18n.t('life_task_progress'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            _Stat(label: I18n.t('life_total_tasks'), value: '${tasks.length}', detail: '$done ${I18n.t('life_completed')}'),
            _Stat(label: I18n.t('life_habits'), value: '${habits.length}', detail: '$completedHabits ${I18n.t('life_done_today')}'),
            _Stat(label: I18n.t('life_goals'), value: '${goals.length}', detail: '$completedGoals ${I18n.t('life_completed')}'),
            _Stat(label: I18n.t('life_notes'), value: '${notes.length}', detail: I18n.t('life_saved_items')),
            _Stat(label: I18n.t('life_achievements'), value: '${achievements.length}', detail: I18n.t('life_recorded')),
            _Stat(label: I18n.t('life_high_priority'), value: '$highPriority', detail: I18n.t('life_need_attention')),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(I18n.t('life_task_status'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('life_task_status_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: pct / 100),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('${I18n.t('life_completed')}: $done'),
                    Text('${I18n.t('life_remaining')}: $open'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(I18n.t('life_upcoming'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('life_upcoming_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                if (upcomingTop.isEmpty)
                  Text(I18n.t('life_no_upcoming'))
                else
                  for (final t in upcomingTop)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.circle, size: 8),
                      title: Text((t['title'] ?? '').toString().isEmpty
                          ? I18n.t('life_untitled')
                          : t['title'].toString()),
                      trailing: Text(_shortDate(_num(t['dueAt']).toInt(), ar)),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(I18n.t('life_recent_notes'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('life_recent_notes_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                if (recentNotes.isEmpty)
                  Text(I18n.t('life_no_notes'))
                else
                  for (final n in recentNotes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.circle, size: 8),
                      title: Text(_noteText(n)),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (onOpen != null) ...[
          FilledButton(
            onPressed: () => onOpen!('tasks'),
            child: Text('➕ ${I18n.t('tasks')}'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => onOpen!('notes'), child: Text(I18n.t('notes'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => onOpen!('habits'), child: Text(I18n.t('habits'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => onOpen!('goals'), child: Text(I18n.t('goals'))),
          const SizedBox(height: 14),
        ],
        Text(I18n.t('life_footer'), style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
      ],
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
  const _Stat({required this.label, required this.value, required this.detail});
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Text(detail, style: const TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
