import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/appearance.dart';
import 'core/clock.dart';
import 'core/sections.dart';
import 'core/app_messenger.dart';
import 'core/app_state.dart';
import 'core/usage.dart';
import 'core/cloud.dart';
import 'sections/health_page.dart';
import 'sections/home_page.dart';
import 'sections/health_extra_page.dart';
import 'sections/health_exercise_page.dart';
import 'sections/calculator_page.dart';
import 'sections/study_page.dart';
import 'sections/dashboards_page.dart';
import 'sections/contacts_page.dart';
import 'sections/reports_page.dart';
import 'sections/fitlife_page.dart';
import 'sections/exercise_library_page.dart';
import 'sections/achievements_page.dart';
import 'sections/labs_page.dart';
import 'sections/pdf_page.dart';
import 'sections/life_page.dart';
import 'sections/life_list_page.dart' show quickAddItem;
import 'core/notify.dart';
import 'sections/html_page.dart';
import 'sections/media_page.dart';
import 'sections/settings_page.dart';
import 'core/i18n.dart';
import 'sections/common.dart';
import 'sections/goals_page.dart';
import 'sections/habits_page.dart';
import 'sections/notes_page.dart';
import 'sections/tasks_page.dart';
import 'sections/shell_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The status bar stays visible (its area takes the app bar gradient); the navigation bar stays hidden.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.top]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  initTimeZones();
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
          scaffoldMessengerKey: appMessengerKey,
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(appState.db, dark: false),
          darkTheme: buildAppTheme(appState.db, dark: true),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => Directionality(
            textDirection: I18n.ar ? TextDirection.rtl : TextDirection.ltr,
            // Web font size (body font-small / large): a text scale on the 15px base.
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(appearanceTextScale(appState.db)),
              ),
              child: child!,
            ),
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
    // Local-first: the app opens straight to Home and keeps all data on the device.
    // Sign-in is linked later (LoginPage stays in the code, see cloudSyncEnabled).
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

  Future<void> _signInGoogle() async {
    setState(() => _busy = true);
    final err = await appState.signInWithGoogle();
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
              decoration: InputDecoration(labelText: I18n.t('email'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: I18n.t('password'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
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
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : _signInGoogle,
              child: Text(I18n.t('continue_google')),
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

/// The app clock shown in the app bar (web datetime bar, updateDateTime()): application time, updated every second.
class _ClockBar extends StatefulWidget {
  const _ClockBar({required this.app});
  final AppState app;

  @override
  State<_ClockBar> createState() => _ClockBarState();
}

class _ClockBarState extends State<_ClockBar> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = displayNow(widget.app.db);
    return Text(
      clockText(now, twelveHour: clockTwelveHour(widget.app.db), ar: I18n.ar),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
    );
  }
}

class _ShellState extends State<Shell> {
  String _section = 'home';
  late final UsageTracker _usage = UsageTracker(appState);

  @override
  void initState() {
    super.initState();
    _usage.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Reminders.requestPermission().then((_) => Reminders.syncTasks(appState.db));
    });
  }

  @override
  void dispose() {
    _usage.stop();
    super.dispose();
  }

  /// Drawer order, grouped by web section (life 1, health 2, reports 4, calculator 10, study 5, HTML 6, PDF 7).
  static const List<String> _order = ['home', 'life_organizing', 'tasks', 'habits', 'notes', 'goals', 'health_dashboard', 'water', 'sleep', 'exercise', 'weight', 'exercise_library', 'weekly_plans', 'reports', 'calc', 'study_dashboard', 'study_tasks', 'study_timer', 'grades', 'achievements', 'chemistry_lab', 'physics_space', 'html_playground', 'html_projects', 'pdf_reader', 'pdf_library', 'contacts', 'media', 'account', 'settings'];

  /// Header text for each section group in the drawer (web section names).
  static const Map<int, String> _sectionHeader = {
    1: 'sec_life',
    2: 'sec_health',
    4: 'sec_reports',
    10: 'sec_calc',
    5: 'sec_study',
    6: 'sec_html',
    7: 'sec_pdf',
  };

  /// Main sections (group headers) that are collapsible; collapsed groups hide their pages.
  final Set<int> _collapsedSections = {};

  /// Bottom bar entries (Life organizing and its pages; Home).
  static const List<SectionNavItem> _navBar = [
    SectionNavItem('home', 'home', Icons.home_rounded),
    SectionNavItem('life_organizing', 'sec_life', Icons.dashboard_rounded),
    SectionNavItem('tasks', 'tasks', Icons.check_circle_outline),
    SectionNavItem('habits', 'habits', Icons.repeat),
    SectionNavItem('notes', 'notes', Icons.sticky_note_2_outlined),
    SectionNavItem('goals', 'goals', Icons.flag_outlined),
  ];

  /// Drawer: main sections with a small arrow that shows or hides their pages (sub-sections).
  /// Pages without a section (home, contacts, media, account, settings) are top-level rows.
  List<Widget> _drawerItems(BuildContext context, void Function(VoidCallback) refresh) {
    final cs = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    final visible = _order.where((s) => _drawerAllowed(s) && pageVisible(appState.db, s)).toList();
    var i = 0;
    while (i < visible.length) {
      final sec = pageSection[visible[i]];
      if (sec == null) {
        rows.add(_drawerTile(context, visible[i], sub: false));
        i++;
        continue;
      }
      final group = <String>[];
      while (i < visible.length && pageSection[visible[i]] == sec) {
        group.add(visible[i]);
        i++;
      }
      final collapsed = _collapsedSections.contains(sec);
      rows.add(InkWell(
        onTap: () => refresh(() {
          if (collapsed) {
            _collapsedSections.remove(sec);
          } else {
            _collapsedSections.add(sec);
          }
        }),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 6),
          child: Row(children: [
            Expanded(
              child: Text(
                I18n.t(_sectionHeader[sec]!),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: cs.primary),
              ),
            ),
            AnimatedRotation(
              turns: collapsed ? -0.25 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: cs.primary),
            ),
          ]),
        ),
      ));
      rows.add(AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: collapsed
            ? const SizedBox(width: double.infinity, height: 0)
            : Column(children: [for (final p in group) _drawerTile(context, p, sub: true)]),
      ));
    }
    return rows;
  }

  Widget _drawerTile(BuildContext context, String s, {required bool sub}) {
    return ListTile(
      selected: _section == s,
      contentPadding: EdgeInsetsDirectional.only(start: sub ? 28 : 16, end: 16),
      leading: Icon(_iconFor(s), size: 20),
      title: Text(I18n.t(s)),
      onTap: () {
        Scaffold.of(context).closeDrawer();
        _open(s);
      },
    );
  }

  /// Web navigate(): a page whose section is switched off opens Home instead.
  void _open(String s) => setState(() => _section = pageVisible(appState.db, s) ? s : 'home');

  /// The bottom-bar entry for the current page ('' when the page has none).
  String _navActive() {
    if (_navBar.any((e) => e.page == _section)) return _section;
    if (pageSection[_section] == 1) return 'life_organizing';
    return '';
  }

  /// Drawer pages: Life pages, plus Home, Account and Settings. Other sections and Contacts/Media are hidden.
  bool _drawerAllowed(String s) => pageSection[s] != null || const {'home', 'account', 'settings'}.contains(s);

  Future<void> _confirmExit() async {
    final ok = await confirmDialog(context, I18n.t('exit_app'), I18n.t('exit_confirm'));
    if (ok) SystemNavigator.pop();
  }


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
        return ExerciseLandingPage(app: appState);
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
      case 'life_organizing':
        return LifeOrganizingPage(app: appState, onOpen: _open);
      case 'pdf_reader':
        return PdfReaderPage(app: appState);
      case 'pdf_library':
        return PdfLibraryPage(app: appState);
      case 'html_playground':
        return HtmlPlaygroundPage(app: appState);
      case 'html_projects':
        return HtmlProjectsPage(app: appState);
      case 'media':
        return const MediaPage();
      case 'chemistry_lab':
        return const LabPlaceholderPage(
          titleAr: 'المختبر الكيميائي',
          titleEn: 'Chemical laboratory',
          headAr: 'بيئة مختبرية كيميائية تفاعلية',
          headEn: 'Interactive chemical laboratory',
          bodyAr: 'سيضم هذا القسم بيئة مختبرية تعليمية لاستكشاف العناصر الكيميائية واختبار خصائصها وتفاعلاتها بصورة تفاعلية.',
          bodyEn: 'An educational laboratory environment for exploring chemical elements and testing their properties and reactions.',
        );
      case 'physics_space':
        return const LabPlaceholderPage(
          titleAr: 'الفيزياء والفضاء',
          titleEn: 'Physics & space',
          headAr: 'عروض وتجارب فيزيائية وفضائية',
          headEn: 'Physics and space presentations',
          bodyAr: 'سيقدم هذا القسم عروضاً وتجارب مرئية تفاعلية في الفيزياء والفضاء والظواهر الكونية.',
          bodyEn: 'Visual interactive presentations and demonstrations about physics, space and cosmic phenomena.',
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
        return HomePage(app: appState, onOpen: _open);
    }
  }

  Widget _toolbar(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Row(children: [
        ThemeToggleButton(app: appState),
        NoticeButton(app: appState),
        Tooltip(
          message: I18n.t('subscription'),
          child: IconButton(
            onPressed: () => showSubscriptionDialog(context),
            icon: const Icon(Icons.workspace_premium_outlined),
          ),
        ),
        _SyncBadge(app: appState),
        const Spacer(),
        Tooltip(
          message: I18n.t('account'),
          child: IconButton(
            onPressed: () => _open('account'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ),
        Tooltip(
          message: I18n.t('exit_app'),
          child: IconButton(onPressed: _confirmExit, icon: const Icon(Icons.logout_rounded)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final colors = titleColors(appState.db);
    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        // The gradient fills the status bar area too, so the bar blends with the app colours.
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('xamyday', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            Opacity(opacity: 0.9, child: _ClockBar(app: appState)),
          ],
        ),
        actions: [
          Tooltip(
            message: I18n.t('more_options'),
            child: IconButton(
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: () => showGlassMenu(context, [
                GlassMenuItem(
                  icon: Icons.add_task_rounded,
                  label: I18n.t('quick_add_task'),
                  onTap: () => quickAddItem(context, appState, 'tasks'),
                ),
                GlassMenuItem(
                  icon: Icons.repeat_rounded,
                  label: I18n.t('quick_add_habit'),
                  onTap: () => quickAddItem(context, appState, 'habits'),
                ),
                GlassMenuItem(
                  icon: Icons.sticky_note_2_outlined,
                  label: I18n.t('quick_add_note'),
                  onTap: () => quickAddItem(context, appState, 'notes'),
                ),
                GlassMenuItem(
                  icon: Icons.flag_outlined,
                  label: I18n.t('quick_add_goal'),
                  onTap: () => quickAddItem(context, appState, 'goals'),
                ),
              ]),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: StatefulBuilder(
            builder: (ctx, refresh) => ListView(
              padding: EdgeInsets.zero,
              children: [
                const DrawerHeader(child: Text('xamyday', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                ..._drawerItems(ctx, refresh),
              ],
            ),
          ),
        ),
      ),
      // Tapping outside a field closes the keyboard; the bottom bar hides while it is open,
      // so the keyboard does not push the bar around.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _toolbar(context),
            const FadeDivider(),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey<String>(_section), child: _body()),
              ),
            ),
          ]),
        ),
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : SectionNavBar(
              items: [for (final e in _navBar) if (pageVisible(appState.db, e.page)) e],
              active: _navActive(),
              onTap: _open,
            ),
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
      case 'life_organizing':
        return Icons.dashboard_outlined;
      case 'pdf_reader':
        return Icons.picture_as_pdf_outlined;
      case 'pdf_library':
        return Icons.library_books_outlined;
      case 'html_playground':
        return Icons.code;
      case 'html_projects':
        return Icons.folder_special_outlined;
      case 'media':
        return Icons.slideshow_outlined;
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

