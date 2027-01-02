// Section visibility (web preferences.sections, SECTIONS in life-app/index.html 1014 and the drawer rules in buildDrawer, 1474).
// Section 1 (Life) is always on. Settings (8), Linkbook/Media (9) are always reachable, as the web's navigate() allows.
import 'core_prefs.dart';

const List<int> defaultSections = [1, 2, 4, 5, 6, 7, 10];

/// Section that each drawer page belongs to. Pages not listed (home, account, settings, contacts, media) are always shown.
const Map<String, int> pageSection = {
  'tasks': 1,
  'habits': 1,
  'notes': 1,
  'goals': 1,
  'life_organizing': 1,
  'health_dashboard': 2,
  'water': 2,
  'sleep': 2,
  'exercise': 2,
  'weight': 2,
  'exercise_library': 2,
  'weekly_plans': 2,
  'reports': 4,
  'calc': 10,
  'study_dashboard': 5,
  'study_tasks': 5,
  'study_timer': 5,
  'grades': 5,
  'achievements': 5,
  'chemistry_lab': 5,
  'physics_space': 5,
  'html_playground': 6,
  'html_projects': 6,
  'pdf_reader': 7,
  'pdf_library': 7,
};

/// Enabled section ids from preferences, always including the mandatory section 1.
/// The app currently offers only the Life organizing section (the other sections are kept in code, off).
const bool onlyLifeSection = true;

List<int> enabledSections(Map<String, dynamic> db) {
  final raw = prefsOf(db)['sections'];
  final ids = onlyLifeSection
      ? <int>{}
      : raw is List
          ? raw.map((e) => e is num ? e.toInt() : int.tryParse(e.toString()) ?? -1).where((e) => e > 0).toSet()
          : defaultSections.toSet();
  ids.add(1);
  return ids.toList()..sort();
}

bool pageVisible(Map<String, dynamic> db, String page) {
  final s = pageSection[page];
  if (s == null) return true;
  return enabledSections(db).contains(s);
}
