import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LifeOrganizerApp());
}

class LifeOrganizerApp extends StatefulWidget {
  const LifeOrganizerApp({super.key});

  @override
  State<LifeOrganizerApp> createState() => _LifeOrganizerAppState();
}

class _LifeOrganizerAppState extends State<LifeOrganizerApp> {
  bool _darkMode = false;
  Color _accent = const Color(0xFF1F4B99);
  String? _wallpaperId;
  double _wallpaperOpacity = 0.16;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'تنظيم الحياة اليومية',
      debugShowCheckedModeBanner: false,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accent,
        brightness: Brightness.light,
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accent,
        brightness: Brightness.dark,
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: SplashGate(
          accent: _accent,
          child: MainShell(
            darkMode: _darkMode,
            accent: _accent,
            wallpaperId: _wallpaperId,
            wallpaperOpacity: _wallpaperOpacity,
            onSetDarkMode: (v) => setState(() => _darkMode = v),
            onSetAccent: (c) => setState(() => _accent = c),
            onSetWallpaper: (id) => setState(() => _wallpaperId = id),
            onSetWallpaperOpacity: (v) => setState(() => _wallpaperOpacity = v),
          ),
        ),
      ),
    );
  }
}

class SplashGate extends StatefulWidget {
  final Color accent;
  final Widget child;
  const SplashGate({super.key, required this.accent, required this.child});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  bool _done = false;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..forward();

    Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [widget.accent, widget.accent.withOpacity(0.75)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.16),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.35)),
              ),
              child: const Icon(Icons.dashboard_customize_outlined,
                  size: 46, color: Colors.white),
            ),
            const SizedBox(height: 22),
            const Text(
              'تنظيم الحياة اليومية',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'بيئتك الهادئة لترتيب يومك',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: 180,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _controller.value,
                    minHeight: 6,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSvgIcon extends StatelessWidget {
  final Color color;
  const _FilterSvgIcon({required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(20, 20),
      painter: _FilterIconPainter(color),
    );
  }
}

class _FilterIconPainter extends CustomPainter {
  final Color color;
  _FilterIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(2, 4)
      ..lineTo(18, 4)
      ..lineTo(12, 11)
      ..lineTo(12, 17)
      ..lineTo(8, 15)
      ..lineTo(8, 11)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FilterIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

class MainShell extends StatefulWidget {
  final bool darkMode;
  final Color accent;
  final String? wallpaperId;
  final double wallpaperOpacity;
  final ValueChanged<bool> onSetDarkMode;
  final ValueChanged<Color> onSetAccent;
  final ValueChanged<String?> onSetWallpaper;
  final ValueChanged<double> onSetWallpaperOpacity;

  const MainShell({
    super.key,
    required this.darkMode,
    required this.accent,
    required this.wallpaperId,
    required this.wallpaperOpacity,
    required this.onSetDarkMode,
    required this.onSetAccent,
    required this.onSetWallpaper,
    required this.onSetWallpaperOpacity,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // 0: tasks, 1: habits, 2: goals, 3: health, 4: finance,
  // 5: notes, 6: alarms, 7: notifications, 8: account, 9: settings
  int _section = 0;

  String _searchQuery = '';
  String _activeFilter = 'الكل';
  String _selectedTone = 'تنبيه كلاسيكي';
  String _userName = '';
  String _userEmail = '';
  String _userBio = '';

  final List<Map<String, dynamic>> _tasks = [];
  final List<Map<String, dynamic>> _habits = [];
  final List<Map<String, dynamic>> _goals = [];
  final List<Map<String, dynamic>> _notes = [];
  final List<Map<String, dynamic>> _finance = [];
  final List<Map<String, dynamic>> _alarms = [];
  final List<Map<String, dynamic>> _notifications = [];

  int _waterCups = 0;
  double _sleepHours = 0;

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _alarmTimer;

  static const _titles = [
    'المهام اليومية',
    'العادات اليومية',
    'الأهداف',
    'الصحة والماء والنوم',
    'الإدارة المالية',
    'الملاحظات',
    'المنبهات والتنبيهات',
    'الإشعارات',
    'الحساب الشخصي',
    'الإعدادات والمظهر',
  ];

  @override
  void initState() {
    super.initState();
    _alarmTimer = Timer.periodic(const Duration(seconds: 20), (_) => _checkAlarms());
  }

  @override
  void dispose() {
    _alarmTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _checkAlarms() {
    final now = TimeOfDay.now();
    final key =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final dayKey = '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}-$key';

    for (final a in _alarms) {
      if (a['enabled'] == true && a['time'] == key && a['lastTriggered'] != dayKey) {
        a['lastTriggered'] = dayKey;
        _triggerTone(a['tone'] as String? ?? _selectedTone);
        setState(() {
          _notifications.insert(0, {
            'title': 'منبه الآن: ${a['title']}',
            'body': 'الساعة $key · النغمة: ${a['tone'] ?? _selectedTone}',
            'date': dayKey,
          });
        });
        if (mounted) {
          showDialog<void>(
            context: context,
            builder: (ctx) => Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text('منبه: ${a['title']}'),
                content: Text('حان الآن الوقت المحدد ($key)'),
                actions: [
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إيقاف'),
                  ),
                ],
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _triggerTone(String tone) async {
    await HapticFeedback.vibrate();
    if (tone == 'رنين قوي') {
      await SystemSound.play(SystemSoundType.alert);
      await Future.delayed(const Duration(milliseconds: 220));
      await SystemSound.play(SystemSoundType.alert);
    } else if (tone == 'نغمة هادئة') {
      await SystemSound.play(SystemSoundType.click);
    } else {
      await SystemSound.play(SystemSoundType.alert);
    }
  }

  void _selectSection(int idx, {bool closeDrawer = false}) {
    setState(() {
      _section = idx;
      _searchQuery = '';
      _activeFilter = 'الكل';
      _searchCtrl.clear();
    });
    if (closeDrawer) Navigator.of(context).pop();
  }

  void _openFilterSheet() {
    List<String> options = ['الكل'];
    if (_section == 0) options = ['الكل', 'عالية', 'متوسطة', 'منخفضة', 'مكتملة', 'قيد التنفيذ'];
    if (_section == 1) options = ['الكل', 'منجزة اليوم', 'غير منجزة'];
    if (_section == 4) options = ['الكل', 'دخل', 'مصروف'];
    if (_section == 6) options = ['الكل', 'مفعل', 'متوقف'];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('تصفية العناصر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: options.map((opt) {
                  return ChoiceChip(
                    label: Text(opt),
                    selected: _activeFilter == opt,
                    onSelected: (_) {
                      setState(() => _activeFilter = opt);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddModal() async {
    final titleCtrl = TextEditingController();
    final extraCtrl = TextEditingController();
    String priority = 'متوسطة';
    String finType = 'مصروف';
    TimeOfDay alarmTime = TimeOfDay.now();
    String tone = _selectedTone;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إضافة في ${_titles[_section]}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: _section == 5 ? 'نص الملاحظة' : 'العنوان',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                if (_section == 0) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: ['عالية', 'متوسطة', 'منخفضة'].map((p) {
                      return ChoiceChip(
                        label: Text('أولوية $p'),
                        selected: priority == p,
                        onSelected: (_) => setModal(() => priority = p),
                      );
                    }).toList(),
                  ),
                ],
                if (_section == 4) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: extraCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'المبلغ',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: ['مصروف', 'دخل'].map((t) {
                      return ChoiceChip(
                        label: Text(t),
                        selected: finType == t,
                        onSelected: (_) => setModal(() => finType = t),
                      );
                    }).toList(),
                  ),
                ],
                if (_section == 6) ...[
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('وقت المنبه'),
                    trailing: Text(
                      '${alarmTime.hour.toString().padLeft(2, '0')}:${alarmTime.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(context: ctx, initialTime: alarmTime);
                      if (picked != null) setModal(() => alarmTime = picked);
                    },
                  ),
                  DropdownButtonFormField<String>(
                    value: tone,
                    decoration: InputDecoration(
                      labelText: 'نغمة التنبيه',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: ['تنبيه كلاسيكي', 'نغمة هادئة', 'رنين قوي']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setModal(() => tone = v);
                        _triggerTone(v);
                      }
                    },
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final txt = titleCtrl.text.trim();
                      if (txt.isEmpty) return;
                      setState(() {
                        if (_section == 0) {
                          _tasks.insert(0, {'title': txt, 'priority': priority, 'done': false});
                        } else if (_section == 1) {
                          _habits.insert(0, {'name': txt, 'done': false, 'streak': 0});
                        } else if (_section == 2) {
                          _goals.insert(0, {'title': txt, 'progress': 0.0});
                        } else if (_section == 4) {
                          final amount = double.tryParse(extraCtrl.text.trim()) ?? 0;
                          if (amount > 0) {
                            _finance.insert(0, {'title': txt, 'amount': amount, 'type': finType});
                          }
                        } else if (_section == 5) {
                          _notes.insert(0, {
                            'text': txt,
                            'date': DateTime.now().toIso8601String().substring(0, 10),
                          });
                        } else if (_section == 6) {
                          final formatted =
                              '${alarmTime.hour.toString().padLeft(2, '0')}:${alarmTime.minute.toString().padLeft(2, '0')}';
                          _alarms.insert(0, {
                            'title': txt,
                            'time': formatted,
                            'tone': tone,
                            'enabled': true,
                          });
                          _notifications.insert(0, {
                            'title': 'تمت جدولة منبه',
                            'body': '$txt عند الساعة $formatted',
                            'date': formatted,
                          });
                        }
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text('حفظ'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    extraCtrl.dispose();
  }

  Widget _topControls() {
    final supportsTopBar = [0, 1, 2, 4, 5, 6].contains(_section);
    if (!supportsTopBar) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'بحث في ${_titles[_section]}...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: widget.accent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openAddModal,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.add, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openFilterSheet,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: _FilterSvgIcon(
                    color: _activeFilter == 'الكل'
                        ? Theme.of(context).colorScheme.onSurface
                        : widget.accent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gradientColors = switch (widget.wallpaperId) {
      'teal' => [const Color(0xFF0F766E), const Color(0xFF14B8A6)],
      'slate' => [const Color(0xFF1E293B), const Color(0xFF475569)],
      'purple' => [const Color(0xFF5B21B6), const Color(0xFF8B5CF6)],
      _ => [widget.accent, widget.accent.withOpacity(0.65)],
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_section], style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            icon: Badge(
              isLabelVisible: _notifications.isNotEmpty,
              label: Text('${_notifications.length}'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => _selectSection(7),
          ),
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _selectSection(9),
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.wallpaperId != null)
            Opacity(
              opacity: widget.wallpaperOpacity.clamp(0.05, 0.7),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
              ),
            ),
          Column(
            children: [
              _topControls(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: KeyedSubtree(
                    key: ValueKey(_section),
                    child: _buildContent(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _section < 5 ? _section : 0,
        onDestinationSelected: (i) => _selectSection(i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.check_circle_outline), label: 'المهام'),
          NavigationDestination(icon: Icon(Icons.repeat), label: 'العادات'),
          NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'الأهداف'),
          NavigationDestination(icon: Icon(Icons.favorite_border), label: 'الصحة'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'المالية'),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            accountName: Text(_userName.isEmpty ? 'حسابي المحلي' : _userName),
            accountEmail: Text(_userEmail.isEmpty ? 'فارغ وجاهز للتخصيص' : _userEmail),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white24,
              child: Text(
                _userName.isEmpty ? 'ح' : _userName.characters.first,
                style: const TextStyle(fontSize: 22, color: Colors.white),
              ),
            ),
            decoration: BoxDecoration(color: widget.accent),
          ),
          _drawerTile(0, Icons.check_circle_outline, 'المهام اليومية'),
          _drawerTile(1, Icons.repeat, 'العادات اليومية'),
          _drawerTile(2, Icons.flag_outlined, 'الأهداف'),
          _drawerTile(3, Icons.favorite_border, 'الصحة والماء والنوم'),
          _drawerTile(4, Icons.account_balance_wallet_outlined, 'الإدارة المالية'),
          _drawerTile(5, Icons.note_outlined, 'الملاحظات'),
          const Divider(),
          _drawerTile(6, Icons.alarm, 'المنبهات والتنبيهات'),
          _drawerTile(7, Icons.notifications_outlined, 'مركز الإشعارات'),
          const Divider(),
          _drawerTile(8, Icons.person_outline, 'الحساب الشخصي'),
          _drawerTile(9, Icons.settings_outlined, 'الإعدادات والخلفية'),
        ],
      ),
    );
  }

  Widget _drawerTile(int idx, IconData icon, String label) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      selected: _section == idx,
      onTap: () => _selectSection(idx, closeDrawer: true),
    );
  }

  Widget _emptyState(String text) {
    return Center(
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }

  Widget _buildContent() {
    switch (_section) {
      case 0:
        final items = _tasks.where((t) {
          final q = _searchQuery;
          final matchesQ = q.isEmpty || (t['title'] as String).toLowerCase().contains(q);
          final matchesF = _activeFilter == 'الكل' ||
              (_activeFilter == 'مكتملة' && t['done'] == true) ||
              (_activeFilter == 'قيد التنفيذ' && t['done'] != true) ||
              t['priority'] == _activeFilter;
          return matchesQ && matchesF;
        }).toList();
        if (items.isEmpty) return _emptyState('لا توجد مهام بعد.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (ctx, i) {
            final t = items[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Checkbox(
                  value: t['done'] == true,
                  onChanged: (v) => setState(() => t['done'] = v ?? false),
                ),
                title: Text(
                  t['title'],
                  style: TextStyle(
                    decoration: t['done'] == true ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text('الأولوية: ${t['priority']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _tasks.remove(t)),
                ),
              ),
            );
          },
        );

      case 1:
        final items = _habits.where((h) {
          final q = _searchQuery;
          final matchesQ = q.isEmpty || (h['name'] as String).toLowerCase().contains(q);
          final matchesF = _activeFilter == 'الكل' ||
              (_activeFilter == 'منجزة اليوم' && h['done'] == true) ||
              (_activeFilter == 'غير منجزة' && h['done'] != true);
          return matchesQ && matchesF;
        }).toList();
        if (items.isEmpty) return _emptyState('لا توجد عادات بعد.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (ctx, i) {
            final h = items[i];
            final done = h['done'] == true;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: IconButton(
                  icon: Icon(
                    done ? Icons.check_circle : Icons.circle_outlined,
                    color: done ? Colors.green : null,
                  ),
                  onPressed: () => setState(() {
                    h['done'] = !done;
                    h['streak'] = ((h['streak'] as int) + (h['done'] == true ? 1 : -1)).clamp(0, 9999);
                  }),
                ),
                title: Text(h['name']),
                subtitle: Text('الالتزام: ${h['streak']} يوم'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _habits.remove(h)),
                ),
              ),
            );
          },
        );

      case 2:
        final items = _goals.where((g) {
          return _searchQuery.isEmpty ||
              (g['title'] as String).toLowerCase().contains(_searchQuery);
        }).toList();
        if (items.isEmpty) return _emptyState('لا توجد أهداف بعد.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (ctx, i) {
            final g = items[i];
            final p = (g['progress'] as double).clamp(0.0, 1.0);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(g['title'], style: const TextStyle(fontWeight: FontWeight.bold))),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => _goals.remove(g)),
                        ),
                      ],
                    ),
                    LinearProgressIndicator(value: p),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('التقدم: ${(p * 100).round()}%'),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () => setState(() => g['progress'] = (p - 0.1).clamp(0.0, 1.0)),
                              child: const Text('-10%'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => g['progress'] = (p + 0.1).clamp(0.0, 1.0)),
                              child: const Text('+10%'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );

      case 3:
        const goal = 8;
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text('شرب الماء اليومي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text('$_waterCups / $goal أكواب', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(value: (_waterCups / goal).clamp(0.0, 1.0), minHeight: 10),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: [
                        FilledButton(
                          onPressed: () => setState(() {
                            if (_waterCups < goal) _waterCups++;
                          }),
                          child: const Text('إضافة كوب'),
                        ),
                        OutlinedButton(
                          onPressed: () => setState(() => _waterCups = 0),
                          child: const Text('إعادة التصفير'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text('ساعات النوم اليوم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text('${_sleepHours.toStringAsFixed(1)} ساعة', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    Slider(
                      value: _sleepHours.clamp(0, 12),
                      min: 0,
                      max: 12,
                      divisions: 24,
                      onChanged: (v) => setState(() => _sleepHours = v),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case 4:
        double income = 0, expense = 0;
        for (final f in _finance) {
          final a = (f['amount'] as num).toDouble();
          if (f['type'] == 'دخل') {
            income += a;
          } else {
            expense += a;
          }
        }
        final items = _finance.where((f) {
          final q = _searchQuery;
          final matchesQ = q.isEmpty || (f['title'] as String).toLowerCase().contains(q);
          final matchesF = _activeFilter == 'الكل' || f['type'] == _activeFilter;
          return matchesQ && matchesF;
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _stat('الدخل', income.toStringAsFixed(2), Colors.green),
                      _stat('المصروف', expense.toStringAsFixed(2), Colors.red),
                      _stat('الصافي', (income - expense).toStringAsFixed(2), widget.accent),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? _emptyState('لا توجد معاملات مالية بعد.')
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      itemBuilder: (ctx, i) {
                        final f = items[i];
                        final isInc = f['type'] == 'دخل';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              isInc ? Icons.arrow_downward : Icons.arrow_upward,
                              color: isInc ? Colors.green : Colors.red,
                            ),
                            title: Text(f['title']),
                            subtitle: Text('${f['type']} · ${(f['amount'] as num).toStringAsFixed(2)}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => setState(() => _finance.remove(f)),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

      case 5:
        final items = _notes.where((n) {
          return _searchQuery.isEmpty ||
              (n['text'] as String).toLowerCase().contains(_searchQuery);
        }).toList();
        if (items.isEmpty) return _emptyState('لا توجد ملاحظات بعد.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (ctx, i) {
            final n = items[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(n['text']),
                subtitle: Text(n['date']),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _notes.remove(n)),
                ),
              ),
            );
          },
        );

      case 6:
        final items = _alarms.where((a) {
          final q = _searchQuery;
          final matchesQ = q.isEmpty || (a['title'] as String).toLowerCase().contains(q);
          final matchesF = _activeFilter == 'الكل' ||
              (_activeFilter == 'مفعل' && a['enabled'] == true) ||
              (_activeFilter == 'متوقف' && a['enabled'] != true);
          return matchesQ && matchesF;
        }).toList();
        if (items.isEmpty) return _emptyState('لا توجد منبهات بعد.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (ctx, i) {
            final a = items[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.alarm),
                title: Text(a['title']),
                subtitle: Text('الوقت: ${a['time']} · النغمة: ${a['tone'] ?? _selectedTone}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: a['enabled'] == true,
                      onChanged: (v) => setState(() => a['enabled'] = v),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => _alarms.remove(a)),
                    ),
                  ],
                ),
              ),
            );
          },
        );

      case 7:
        if (_notifications.isEmpty) return _emptyState('لا توجد إشعارات حالياً.');
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _notifications.length,
          itemBuilder: (ctx, i) {
            final n = _notifications[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(n['title']),
                subtitle: Text(n['body']),
              ),
            );
          },
        );

      case 8:
        return _AccountPage(
          name: _userName,
          email: _userEmail,
          bio: _userBio,
          onSave: (n, e, b) => setState(() {
            _userName = n;
            _userEmail = e;
            _userBio = b;
          }),
        );

      default:
        return _buildSettings();
    }
  }

  Widget _stat(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildSettings() {
    const colors = [
      Color(0xFF1F4B99),
      Color(0xFF0F766E),
      Color(0xFF6D28D9),
      Color(0xFFB45309),
      Color(0xFFBE123C),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: const Text('الوضع الليلي'),
            value: widget.darkMode,
            onChanged: widget.onSetDarkMode,
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('نغمة التنبيه الافتراضية', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _selectedTone,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: ['تنبيه كلاسيكي', 'نغمة هادئة', 'رنين قوي']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _selectedTone = v);
                      _triggerTone(v);
                    }
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _triggerTone(_selectedTone),
                  icon: const Icon(Icons.volume_up_outlined),
                  label: const Text('تجربة نغمة التنبيه'),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('لون التطبيق الرئيسي', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: colors.map((c) {
                    final selected = c.value == widget.accent.value;
                    return InkWell(
                      onTap: () => widget.onSetAccent(c),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: selected ? Border.all(width: 3, color: Colors.black87) : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('خلفية التطبيق', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in [
                      {'id': 'blue', 'label': 'أزرق'},
                      {'id': 'teal', 'label': 'أخضر'},
                      {'id': 'slate', 'label': 'داكن'},
                      {'id': 'purple', 'label': 'بنفسجي'},
                    ])
                      ChoiceChip(
                        label: Text(p['label']!),
                        selected: widget.wallpaperId == p['id'],
                        onSelected: (_) => widget.onSetWallpaper(p['id']),
                      ),
                    if (widget.wallpaperId != null)
                      TextButton(
                        onPressed: () => widget.onSetWallpaper(null),
                        child: const Text('إزالة'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AccountPage extends StatefulWidget {
  final String name;
  final String email;
  final String bio;
  final void Function(String, String, String) onSave;

  const _AccountPage({
    required this.name,
    required this.email,
    required this.bio,
    required this.onSave,
  });

  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  late TextEditingController _name;
  late TextEditingController _email;
  late TextEditingController _bio;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.name);
    _email = TextEditingController(text: widget.email);
    _bio = TextEditingController(text: widget.bio);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'الاسم الكامل',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _email,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bio,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نبذة عنك',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      widget.onSave(_name.text.trim(), _email.text.trim(), _bio.text.trim());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حفظ بيانات الحساب.')),
                      );
                    },
                    child: const Text('حفظ بيانات الحساب'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
