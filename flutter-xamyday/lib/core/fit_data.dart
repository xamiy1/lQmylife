// Shared FitLife data helpers, ported from the web app's health section (life-app/index.html).
import 'dart:convert';

import 'exercise_data.dart';
import 'i18n.dart';

/// Day keys in the order the web uses for planTemplates() and checkPlanWeek() (sunday first).
const List<String> fitDayKeys = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];

/// Day order the web uses for getDays() (DAYS_KEYS): saturday first. The plan editor grid uses this order.
const List<String> fitDayGridKeys = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

String fitDayName(String key) {
  const en = {
    'sunday': 'Sunday', 'monday': 'Monday', 'tuesday': 'Tuesday', 'wednesday': 'Wednesday',
    'thursday': 'Thursday', 'friday': 'Friday', 'saturday': 'Saturday',
  };
  const ar = {
    'sunday': 'الأحد', 'monday': 'الاثنين', 'tuesday': 'الثلاثاء', 'wednesday': 'الأربعاء',
    'thursday': 'الخميس', 'friday': 'الجمعة', 'saturday': 'السبت',
  };
  return (I18n.ar ? ar : en)[key] ?? key;
}

/// Makes sure DB.fitlife has the web shape: {plans, todayDone, completedWeeks}.
Map<String, dynamic> fitOf(Map<String, dynamic> db) {
  if (db['fitlife'] is! Map) db['fitlife'] = <String, dynamic>{};
  final f = db['fitlife'] as Map;
  if (f['plans'] is! List) f['plans'] = <dynamic>[];
  if (f['todayDone'] is! Map) f['todayDone'] = <String, dynamic>{};
  if (f['completedWeeks'] is! Map) f['completedWeeks'] = <String, dynamic>{};
  return f.cast<String, dynamic>();
}

class FitCategory {
  const FitCategory(this.id, this.label);
  final String id;
  final String label;
}

/// Same ids and order as the web CAT_KEYS.
List<FitCategory> fitCategories() {
  final ar = I18n.ar;
  return [
    FitCategory('chest', ar ? 'الصدر' : 'Chest'),
    FitCategory('back', ar ? 'الظهر' : 'Back'),
    FitCategory('legs', ar ? 'الأرجل' : 'Legs'),
    FitCategory('shoulders', ar ? 'الأكتاف' : 'Shoulders'),
    FitCategory('arms', ar ? 'الذراعين' : 'Arms'),
    FitCategory('abs', ar ? 'البطن' : 'Abs'),
    FitCategory('cardio', ar ? 'كارديو' : 'Cardio'),
    FitCategory('flex', ar ? 'مرونة' : 'Flexibility'),
  ];
}

List<Exercise> exerciseDb() => I18n.ar ? exerciseDbAr : exerciseDbEn;

/// Web getExercisesByCat(cat).
List<Exercise> exercisesByCat(String cat) => cat == 'all' ? exerciseDb() : exerciseDb().where((e) => e.cat == cat).toList();

/// JS `a || b` for stored values: null, '' and 0 are falsy.
Object fitOr(Object? v, Object fallback) {
  if (v == null || v == '' || v == 0) return fallback;
  return v;
}

/// Plan days as a list of exercise maps (empty when the day has none).
List<Map<String, dynamic>> fitDayList(Map<String, dynamic> plan, String day) {
  final days = plan['days'];
  if (days is! Map) return const [];
  final list = days[day];
  if (list is! List) return const [];
  return list.whereType<Map<String, dynamic>>().toList();
}

/// Web: getDays().filter(d => (p.days[d.key]||[]).length).length
int fitTrainingDays(Map<String, dynamic> plan) => fitDayKeys.where((d) => fitDayList(plan, d).isNotEmpty).length;

/// Web: DAYS.reduce((s,d)=> s + (p.days[d.key]||[]).length, 0)
int fitExerciseTotal(Map<String, dynamic> plan) => fitDayKeys.fold<int>(0, (s, d) => s + fitDayList(plan, d).length);

const _enMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _arMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// Web arShort(ts): day (2 digits) and short month.
String fitShortDate(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final day = d.day.toString().padLeft(2, '0');
  return I18n.ar ? '$day ${_arMonths[d.month - 1]}' : '${_enMonths[d.month - 1]} $day';
}

/// Deep copy of a JSON-compatible plan map.
Map<String, dynamic> fitCopy(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

class PlanTemplate {
  PlanTemplate(this.id, this.name, this.goal, this.level, this.days, this.startDate);
  final String id;
  final String name;
  final String goal;
  final String level;
  final Map<String, List<Map<String, dynamic>>> days;
  // Web: startDate/created are Date.now() at the moment the templates are built.
  final int startDate;

  int get trainingDays => days.values.where((l) => l.isNotEmpty).length;
}

/// Port of the web planTemplates(): 120 deterministic plans built from the library.
List<PlanTemplate> buildPlanTemplates(int nowMs) {
  final all = exerciseDb();
  final cats = fitCategories();
  const levels = ['beginner', 'intermediate', 'advanced'];
  final out = <PlanTemplate>[];
  for (var i = 0; i < 120; i++) {
    final cat = cats[i % cats.length];
    final pool = all.where((e) => e.cat == cat.id).toList();
    final src = pool.isNotEmpty ? pool : all;
    final count = src.length < 5 ? src.length : 5;
    final chosen = [for (var j = 0; j < count; j++) src[(i * 3 + j * 2) % src.length]];
    final schedule = {for (final d in fitDayKeys) d: <Map<String, dynamic>>[]};
    final picks = [fitDayKeys[i % 7], fitDayKeys[(i + 2) % 7], fitDayKeys[(i + 4) % 7]];
    for (var j = 0; j < picks.length; j++) {
      // JS: chosen.slice(j % 2, j % 2 + 3)
      final from = j % 2 < chosen.length ? j % 2 : chosen.length;
      final to = j % 2 + 3 < chosen.length ? j % 2 + 3 : chosen.length;
      for (var k = from; k < to; k++) {
        schedule[picks[j]]!.add({'name': chosen[k].name, 'sets': '3', 'reps': '10', 'rest': '60', 'done': false});
      }
    }
    out.add(PlanTemplate(
      'hf_template_$i',
      '${I18n.ar ? 'خطة ' : 'Plan '}${i + 1} · ${cat.label}',
      cat.label,
      levels[i % 3],
      schedule,
      nowMs,
    ));
  }
  return out;
}
