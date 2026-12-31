import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_state.dart';
import 'core/cloud.dart';
import 'core/db.dart';
import 'sections/health_page.dart';
import 'sections/health_extra_page.dart';
import 'sections/study_page.dart';
import 'sections/dashboards_page.dart';
import 'sections/contacts_page.dart';
import 'sections/reports_page.dart';
import 'sections/fitlife_page.dart';
import 'sections/exercise_library_page.dart';
import 'sections/achievements_page.dart';
import 'sections/labs_page.dart';
import 'sections/pdf_page.dart';
import 'core/i18n.dart';
import 'core/util.dart';
import 'sections/common.dart';
import 'sections/goals_page.dart';
import 'sections/habits_page.dart';
import 'sections/notes_page.dart';
import 'sections/tasks_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Hide the device navigation bar, like the previous build.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const XamydayApp());
}

final AppState appState = AppState();

class XamydayApp extends StatelessWidget {
  const XamydayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final dark = appState.db['dark'] == true;
        return MaterialApp(
          title: 'xamyday',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F7CFF), brightness: Brightness.light),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F7CFF), brightness: Brightness.dark),
            useMaterial3: true,
          ),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => Directionality(
            textDirection: I18n.ar ? TextDirection.rtl : TextDirection.ltr,
            child: child!,
          ),
          // Not const: the app rebuilds when data or language changes.
          home: RootGate(),
        );
      },
    );
  }
}

/// Splash (7 seconds, like the web app), then login or the main shell.
class RootGate extends StatefulWidget {
  const RootGate({super.key});
  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    appState.load();
    Future.delayed(const Duration(seconds: 7), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone || !appState.loaded) return const _Splash();
    final loggedIn = (appState.db['auth'] as Map)['isLoggedIn'] == true;
    final guestChosen = appState.db['guest'] == true;
    if (!loggedIn && !guestChosen) return LoginPage();
    return Shell();
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('xamyday', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(I18n.t('tagline')),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _create = false;
  bool _busy = false;

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _password.text;
    if (!email.contains('@')) return showToast(context, I18n.t('validation_email'));
    if (pass.length < 6) return showToast(context, I18n.t('validation_password'));
    setState(() => _busy = true);
    final err = await appState.signIn(email, pass, create: _create);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) showToast(context, err);
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) return showToast(context, I18n.t('validation_email'));
    try {
      await Cloud.sendPasswordReset(email);
      if (mounted) showToast(context, I18n.t('reset_sent'));
    } on CloudException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            const Text('xamyday', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(I18n.t('login_sub'), textAlign: TextAlign.center),
            const SizedBox(height: 28),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: I18n.t('email'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: I18n.t('password'), border: const OutlineInputBorder()),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_create ? I18n.t('sign_up') : I18n.t('sign_in')),
            ),
            TextButton(
              onPressed: () => setState(() => _create = !_create),
              child: Text(_create ? I18n.t('sign_in') : I18n.t('sign_up')),
            ),
            TextButton(onPressed: _reset, child: Text(I18n.t('forgot_password'))),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                appState.db['guest'] = true;
                appState.save();
              },
              child: Text(I18n.t('skip_login')),
            ),
          ],
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  String _section = 'home';

  static const List<String> _order = ['home', 'tasks', 'habits', 'notes', 'goals', 'health_dashboard', 'reports', 'fitlife', 'exercise_library', 'weekly_plans', 'water', 'sleep', 'exercise', 'weight', 'study_dashboard', 'study_tasks', 'study_timer', 'grades', 'calc', 'contacts', 'achievements', 'chemistry_lab', 'physics_space', 'pdf_reader', 'pdf_library', 'account', 'settings'];

  String _title() => I18n.t(_section);

  Widget _body() {
    switch (_section) {
      case 'tasks':
        return TasksPage(app: appState);
      case 'habits':
        return HabitsPage(app: appState);
      case 'notes':
        return NotesPage(app: appState);
      case 'goals':
        return GoalsPage(app: appState);
      case 'health_dashboard':
        return HealthDashboardPage(app: appState);
      case 'study_dashboard':
        return StudyDashboardPage(app: appState);
      case 'exercise':
        return ExercisePage(app: appState);
      case 'weight':
        return WeightPage(app: appState);
      case 'study_tasks':
        return StudyTasksPage(app: appState);
      case 'study_timer':
        return StudyTimerPage(app: appState);
      case 'grades':
        return StudyGradesPage(app: appState);
      case 'calc':
        return const CalculatorPage();
      case 'contacts':
        return ContactVaultPage(app: appState);
      case 'reports':
        return ReportsPage(app: appState);
      case 'fitlife':
        return FitLifePage(app: appState);
      case 'exercise_library':
        return const ExerciseLibraryPage();
      case 'weekly_plans':
        return WeeklyPlansPage(app: appState);
      case 'achievements':
        return AchievementsPage(app: appState);
      case 'pdf_reader':
        return PdfReaderPage(app: appState);
      case 'pdf_library':
        return PdfLibraryPage(app: appState);
      case 'chemistry_lab':
        return const LabPlaceholderPage(
          titleAr: 'المختبر الكيميائي',
          titleEn: 'Chemical laboratory',
          bodyAr: 'بيئة مختبرية كيميائية تفاعلية. هذا القسم قيد الإعداد ولم يُفعَّل بعد.',
          bodyEn: 'Interactive chemical laboratory. This section is being prepared and is not active yet.',
        );
      case 'physics_space':
        return const LabPlaceholderPage(
          titleAr: 'الفيزياء والفضاء',
          titleEn: 'Physics & space',
          bodyAr: 'عروض وتجارب فيزيائية وفضائية. هذا القسم قيد الإعداد ولم يُفعَّل بعد.',
          bodyEn: 'Physics and space presentations. This section is being prepared and is not active yet.',
        );
      case 'water':
        return WaterPage(app: appState);
      case 'sleep':
        return SleepPage(app: appState);
      case 'account':
        return AccountPage(app: appState);
      case 'settings':
        return SettingsPage(app: appState);
      default:
        return HomePage(app: appState, onOpen: (s) => setState(() => _section = s));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title()),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: _SyncBadge(app: appState)),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const DrawerHeader(child: Text('xamyday', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
              for (final s in _order)
                ListTile(
                  selected: _section == s,
                  leading: Icon(_iconFor(s)),
                  title: Text(I18n.t(s)),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _section = s);
                  },
                ),
            ],
          ),
        ),
      ),
      body: SafeArea(child: _body()),
    );
  }

  IconData _iconFor(String s) {
    switch (s) {
      case 'tasks':
        return Icons.check_circle_outline;
      case 'habits':
        return Icons.repeat;
      case 'notes':
        return Icons.sticky_note_2_outlined;
      case 'goals':
        return Icons.flag_outlined;
      case 'health_dashboard':
        return Icons.favorite_outline;
      case 'study_dashboard':
        return Icons.dashboard_outlined;
      case 'exercise':
        return Icons.fitness_center;
      case 'weight':
        return Icons.monitor_weight_outlined;
      case 'study_tasks':
        return Icons.assignment_outlined;
      case 'study_timer':
        return Icons.timer_outlined;
      case 'grades':
        return Icons.school_outlined;
      case 'calc':
        return Icons.calculate_outlined;
      case 'contacts':
        return Icons.contacts_outlined;
      case 'reports':
        return Icons.bar_chart;
      case 'fitlife':
        return Icons.sports_gymnastics;
      case 'exercise_library':
        return Icons.menu_book_outlined;
      case 'weekly_plans':
        return Icons.calendar_view_week_outlined;
      case 'achievements':
        return Icons.emoji_events_outlined;
      case 'pdf_reader':
        return Icons.picture_as_pdf_outlined;
      case 'pdf_library':
        return Icons.library_books_outlined;
      case 'chemistry_lab':
        return Icons.science_outlined;
      case 'physics_space':
        return Icons.rocket_launch_outlined;
      case 'water':
        return Icons.water_drop_outlined;
      case 'sleep':
        return Icons.bedtime_outlined;
      case 'account':
        return Icons.person_outline;
      case 'settings':
        return Icons.settings_outlined;
      default:
        return Icons.home_outlined;
    }
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    IconData icon;
    String tip;
    switch (app.syncStatus) {
      case 'synced':
        icon = Icons.cloud_done_outlined;
        tip = I18n.t('synced');
        break;
      case 'syncing':
        icon = Icons.cloud_sync_outlined;
        tip = '...';
        break;
      case 'failed':
        icon = Icons.cloud_off_outlined;
        tip = I18n.t('sync_failed');
        break;
      case 'offline':
        icon = Icons.cloud_off_outlined;
        tip = I18n.t('offline');
        break;
      default:
        icon = Icons.cloud_queue_outlined;
        tip = I18n.t('sync_off');
    }
    return Tooltip(message: tip, child: Icon(icon));
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.app, required this.onOpen});
  final AppState app;
  final void Function(String) onOpen;

  @override
  Widget build(BuildContext context) {
    final tasks = listOf(app.db, 'tasks');
    final habits = listOf(app.db, 'habits');
    final notes = listOf(app.db, 'notes');
    final goals = listOf(app.db, 'goals');
    final done = tasks.where((t) => t['done'] == true).length;
    final habitDone = habits.where((h) => h['done'] == true).length;
    int pct(int a, int b) => b == 0 ? 0 : (a / b * 100).round();
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? (I18n.ar ? 'صباح الخير' : 'Good morning')
        : hour < 17
            ? (I18n.ar ? 'نهارك سعيد' : 'Have a nice day')
            : (I18n.ar ? 'مساء الخير' : 'Good evening');
    final cards = [
      (I18n.t('tasks'), '$done/${tasks.length}', 'tasks', pct(done, tasks.length)),
      (I18n.t('habits'), '$habitDone/${habits.length}', 'habits', pct(habitDone, habits.length)),
      (I18n.t('notes'), '${notes.length}', 'notes', 0),
      (I18n.t('goals'), '${goals.length}', 'goals', 0),
      _waterCard(app),
      _sleepCard(app),
      _exerciseCard(app),
      _studyCard(app),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(greeting, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(todayKey(), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            for (final c in cards)
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onOpen(c.$3),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(c.$2, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                        LinearProgressIndicator(value: c.$4 / 100),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// Summary cards for the home screen; values come from the same fields the section pages write.
(String, String, String, int) _waterCard(AppState app) {
  final rec = (app.db['waterDaily'] as Map?)?[healthDayKey(app.db)] as Map?;
  final intake = ((rec?['intakeMl'] ?? 0) as num).toDouble();
  final goal = ((app.db['waterGoalMl'] ?? 2000) as num).toDouble();
  final pct = goal <= 0 ? 0 : (intake / goal * 100).clamp(0, 100).round();
  return (I18n.t('water'), '${intake.round()}/${goal.round()} ml', 'water', pct);
}

(String, String, String, int) _sleepCard(AppState app) {
  final h = ((((app.db['sleep'] as Map?) ?? const {})[healthDayKey(app.db)]) ?? 0) as num;
  final target = ((app.db['preferences'] as Map?)?['sleepGoalHours'] ?? 8) as num;
  final pct = target <= 0 ? 0 : (h / target * 100).clamp(0, 100).round();
  return (I18n.t('sleep'), h > 0 ? '${h.toStringAsFixed(1)} h' : '—', 'sleep', pct);
}

(String, String, String, int) _exerciseCard(AppState app) {
  final today = todayKey();
  final mins = listOf(app.db, 'exercises')
      .where((e) => e['date'] == today)
      .fold<int>(0, (a, e) => a + ((e['minutes'] ?? 0) as num).toInt());
  return (I18n.t('exercise'), '$mins min', 'exercise', mins > 0 ? 100 : 0);
}

(String, String, String, int) _studyCard(AppState app) {
  final study = app.db['study'] as Map?;
  final tasks = ((study?['tasks'] as List?) ?? const []).whereType<Map>().toList();
  final done = tasks.where((t) => t['done'] == true).length;
  return (I18n.t('study_tasks'), '$done/${tasks.length}', 'study_tasks', tasks.isEmpty ? 0 : (done / tasks.length * 100).round());
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final auth = app.db['auth'] as Map;
    final signedIn = auth['isLoggedIn'] == true;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('account'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person),
            title: Text(signedIn ? '${I18n.t('signed_in_as')}: ${auth['email']}' : I18n.t('skip_login')),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restart_alt),
            title: Text(I18n.t('reset_account')),
            onTap: () async {
              final ok = await confirmDialog(context, I18n.t('reset_account'), I18n.t('reset_account_msg'));
              if (!ok) return;
              app.resetData();
              if (context.mounted) showToast(context, I18n.t('reset_done'));
            },
          ),
        ),
        if (signedIn)
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout),
              title: Text(I18n.t('logout')),
              onTap: () async {
                final ok = await confirmDialog(context, I18n.t('logout'), I18n.t('logout_confirm'));
                if (!ok) return;
                await app.signOut(keepLocal: true);
              },
            ),
          ),
      ],
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('settings'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.translate),
            title: Text(I18n.t('language')),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ar', label: Text('العربية')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {I18n.lang},
              onSelectionChanged: (s) => app.setLanguage(s.first),
            ),
          ),
        ),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: Text(I18n.t('dark_mode')),
            value: app.db['dark'] == true,
            onChanged: (v) => app.setDark(v),
          ),
        ),
      ],
    );
  }
}
