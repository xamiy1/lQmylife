import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static const String _storageKey = 'mylife_flutter_pro_v1';

  bool _darkMode = false;
  Color _accent = const Color(0xFF1F4B99);
  String? _wallpaperPath;
  double _wallpaperOpacity = 0.18;

  String _userName = '';
  String _userEmail = '';
  String _userBio = '';

  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _habits = [];
  List<Map<String, dynamic>> _goals = [];
  List<Map<String, dynamic>> _notes = [];
  List<Map<String, dynamic>> _finance = [];
  List<Map<String, dynamic>> _alarms = [];
  List<Map<String, dynamic>> _notifications = [];

  int _waterCups = 0;
  double _sleepHours = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _darkMode = data['darkMode'] == true;
        _accent = Color(data['accent'] as int? ?? 0xFF1F4B99);
        _wallpaperPath = data['wallpaperPath'] as String?;
        _wallpaperOpacity = (data['wallpaperOpacity'] as num?)?.toDouble() ?? 0.18;
        _userName = data['userName'] as String? ?? '';
        _userEmail = data['userEmail'] as String? ?? '';
        _userBio = data['userBio'] as String? ?? '';
        _waterCups = data['waterCups'] as int? ?? 0;
        _sleepHours = (data['sleepHours'] as num?)?.toDouble() ?? 0;
        _tasks = List<Map<String, dynamic>>.from(data['tasks'] ?? []);
        _habits = List<Map<String, dynamic>>.from(data['habits'] ?? []);
        _goals = List<Map<String, dynamic>>.from(data['goals'] ?? []);
        _notes = List<Map<String, dynamic>>.from(data['notes'] ?? []);
        _finance = List<Map<String, dynamic>>.from(data['finance'] ?? []);
        _alarms = List<Map<String, dynamic>>.from(data['alarms'] ?? []);
        _notifications = List<Map<String, dynamic>>.from(data['notifications'] ?? []);
      });
    } catch (_) {}
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'darkMode': _darkMode,
      'accent': _accent.value,
      'wallpaperPath': _wallpaperPath,
      'wallpaperOpacity': _wallpaperOpacity,
      'userName': _userName,
      'userEmail': _userEmail,
      'userBio': _userBio,
      'waterCups': _waterCups,
      'sleepHours': _sleepHours,
      'tasks': _tasks,
      'habits': _habits,
      'goals': _goals,
      'notes': _notes,
      'finance': _finance,
      'alarms': _alarms,
      'notifications': _notifications,
    };
    await prefs.setString(_storageKey, jsonEncode(payload));
  }

  void _update(VoidCallback fn) {
    setState(fn);
    _saveData();
  }

  void _pushNotification(String title, String body) {
    _notifications.insert(0, {
      'title': title,
      'body': body,
      'date': DateTime.now().toIso8601String().substring(0, 16).replaceFirst('T', ' '),
    });
  }

  Future<void> _resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    setState(() {
      _darkMode = false;
      _accent = const Color(0xFF1F4B99);
      _wallpaperPath = null;
      _wallpaperOpacity = 0.18;
      _userName = '';
      _userEmail = '';
      _userBio = '';
      _waterCups = 0;
      _sleepHours = 0;
      _tasks = [];
      _habits = [];
      _goals = [];
      _notes = [];
      _finance = [];
      _alarms = [];
      _notifications = [];
    });
  }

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
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accent,
        brightness: Brightness.dark,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MainShell(
          darkMode: _darkMode,
          accent: _accent,
          wallpaperPath: _wallpaperPath,
          wallpaperOpacity: _wallpaperOpacity,
          userName: _userName,
          userEmail: _userEmail,
          userBio: _userBio,
          tasks: _tasks,
          habits: _habits,
          goals: _goals,
          notes: _notes,
          finance: _finance,
          alarms: _alarms,
          notifications: _notifications,
          waterCups: _waterCups,
          sleepHours: _sleepHours,
          onUpdate: _update,
          onPushNotification: _pushNotification,
          onSetDarkMode: (v) => _update(() => _darkMode = v),
          onSetAccent: (c) => _update(() => _accent = c),
          onSetWallpaper: (p) => _update(() => _wallpaperPath = p),
          onSetWallpaperOpacity: (v) => _update(() => _wallpaperOpacity = v),
          onSaveAccount: (n, e, b) => _update(() {
            _userName = n;
            _userEmail = e;
            _userBio = b;
            _pushNotification('تم تحديث الحساب', 'تم حفظ بيانات ملفك الشخصي محلياً.');
          }),
          onSetWater: (w) => _update(() => _waterCups = w),
          onSetSleep: (s) => _update(() => _sleepHours = s),
          onResetAll: _resetAll,
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final bool darkMode;
  final Color accent;
  final String? wallpaperPath;
  final double wallpaperOpacity;
  final String userName;
  final String userEmail;
  final String userBio;
  final List<Map<String, dynamic>> tasks;
  final List<Map<String, dynamic>> habits;
  final List<Map<String, dynamic>> goals;
  final List<Map<String, dynamic>> notes;
  final List<Map<String, dynamic>> finance;
  final List<Map<String, dynamic>> alarms;
  final List<Map<String, dynamic>> notifications;
  final int waterCups;
  final double sleepHours;
  final void Function(VoidCallback) onUpdate;
  final void Function(String, String) onPushNotification;
  final ValueChanged<bool> onSetDarkMode;
  final ValueChanged<Color> onSetAccent;
  final ValueChanged<String?> onSetWallpaper;
  final ValueChanged<double> onSetWallpaperOpacity;
  final void Function(String, String, String) onSaveAccount;
  final ValueChanged<int> onSetWater;
  final ValueChanged<double> onSetSleep;
  final Future<void> Function() onResetAll;

  const MainShell({
    super.key,
    required this.darkMode,
    required this.accent,
    required this.wallpaperPath,
    required this.wallpaperOpacity,
    required this.userName,
    required this.userEmail,
    required this.userBio,
    required this.tasks,
    required this.habits,
    required this.goals,
    required this.notes,
    required this.finance,
    required this.alarms,
    required this.notifications,
    required this.waterCups,
    required this.sleepHours,
    required this.onUpdate,
    required this.onPushNotification,
    required this.onSetDarkMode,
    required this.onSetAccent,
    required this.onSetWallpaper,
    required this.onSetWallpaperOpacity,
    required this.onSaveAccount,
    required this.onSetWater,
    required this.onSetSleep,
    required this.onResetAll,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // 0: tasks, 1: habits, 2: goals, 3: health, 4: finance,
  // 5: notes, 6: alarms, 7: notifications, 8: account, 9: settings
  int _section = 0;

  final TextEditingController _input = TextEditingController();
  final TextEditingController _amountInput = TextEditingController();
  String _taskPriority = 'متوسطة';
  String _taskFilter = 'الكل';
  String _financeType = 'مصروف';

  @override
  void dispose() {
    _input.dispose();
    _amountInput.dispose();
    super.dispose();
  }

  static const _titles = [
    'المهام اليومية',
    'العادات اليومية',
    'الأهداف',
    'الصحة والماء والنوم',
    'الإدارة المالية',
    'الملاحظات',
    'المنبهات والتنبيهات',
    'مركز الإشعارات',
    'الحساب الشخصي',
    'الإعدادات والمظهر',
  ];

  void _selectSection(int idx, {bool closeDrawer = false}) {
    setState(() => _section = idx);
    if (closeDrawer) Navigator.of(context).pop();
  }

  Future<void> _pickWallpaper() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        widget.onSetWallpaper(picked.path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر اختيار الصورة من الجهاز.')),
      );
    }
  }

  Future<void> _addAlarm() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null) return;
    if (!mounted) return;

    final labelCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة منبه / تنبيه'),
          content: TextField(
            controller: labelCtrl,
            decoration: const InputDecoration(
              labelText: 'عنوان المنبه',
              hintText: 'مثال: شرب الماء أو وقت النوم',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final formatted =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      final title = labelCtrl.text.trim().isEmpty ? 'منبه $formatted' : labelCtrl.text.trim();
      widget.onUpdate(() {
        widget.alarms.add({'title': title, 'time': formatted, 'enabled': true});
        widget.onPushNotification('تمت إضافة منبه', '$title عند الساعة $formatted');
      });
    }
    labelCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasWallpaper =
        widget.wallpaperPath != null && File(widget.wallpaperPath!).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_section]),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            icon: Badge(
              isLabelVisible: widget.notifications.isNotEmpty,
              label: Text('${widget.notifications.length}'),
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
          if (hasWallpaper)
            Opacity(
              opacity: widget.wallpaperOpacity.clamp(0.05, 0.8),
              child: Image.file(
                File(widget.wallpaperPath!),
                fit: BoxFit.cover,
              ),
            ),
          _buildContent(),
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
            accountName: Text(widget.userName.isEmpty ? 'حسابي المحلي' : widget.userName),
            accountEmail: Text(
              widget.userEmail.isEmpty ? 'تخزين محلي داخل الجهاز' : widget.userEmail,
            ),
            currentAccountPicture: CircleAvatar(
              child: Text(
                widget.userName.isEmpty ? 'ح' : widget.userName.characters.first,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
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

  Widget _buildContent() {
    switch (_section) {
      case 0:
        return _buildTasks();
      case 1:
        return _buildHabits();
      case 2:
        return _buildGoals();
      case 3:
        return _buildHealth();
      case 4:
        return _buildFinance();
      case 5:
        return _buildNotes();
      case 6:
        return _buildAlarms();
      case 7:
        return _buildNotifications();
      case 8:
        return _AccountPage(
          name: widget.userName,
          email: widget.userEmail,
          bio: widget.userBio,
          onSave: widget.onSaveAccount,
        );
      default:
        return _buildSettings();
    }
  }

  Widget _inputBar(String hint, VoidCallback onAdd) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              onSubmitted: (_) => onAdd(),
              decoration: InputDecoration(
                hintText: hint,
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: onAdd, child: const Text('إضافة')),
        ],
      ),
    );
  }

  Widget _buildTasks() {
    final filtered = widget.tasks.where((t) {
      if (_taskFilter == 'الكل') return true;
      return t['priority'] == _taskFilter;
    }).toList();

    return Column(
      children: [
        _inputBar('أضف مهمة جديدة...', () {
          final txt = _input.text.trim();
          if (txt.isEmpty) return;
          widget.onUpdate(() {
            widget.tasks.add({'title': txt, 'priority': _taskPriority, 'done': false});
            _input.clear();
          });
        }),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: ['عالية', 'متوسطة', 'منخفضة'].map((p) {
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text('أولوية $p'),
                  selected: _taskPriority == p,
                  onSelected: (_) => setState(() => _taskPriority = p),
                ),
              );
            }).toList(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: ['الكل', 'عالية', 'متوسطة', 'منخفضة'].map((f) {
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: FilterChip(
                  label: Text('عرض: $f'),
                  selected: _taskFilter == f,
                  onSelected: (_) => setState(() => _taskFilter = f),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد مهام بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final t = filtered[i];
                    final realIndex = widget.tasks.indexOf(t);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: Checkbox(
                          value: t['done'] == true,
                          onChanged: (v) => widget.onUpdate(() => t['done'] = v ?? false),
                        ),
                        title: Text(
                          t['title'] ?? '',
                          style: TextStyle(
                            decoration: t['done'] == true ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        subtitle: Text('الأولوية: ${t['priority']}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              widget.onUpdate(() => widget.tasks.removeAt(realIndex)),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildHabits() {
    return Column(
      children: [
        _inputBar('أضف عادة يومية...', () {
          final txt = _input.text.trim();
          if (txt.isEmpty) return;
          widget.onUpdate(() {
            widget.habits.add({'name': txt, 'done': false, 'streak': 0});
            _input.clear();
          });
        }),
        Expanded(
          child: widget.habits.isEmpty
              ? const Center(child: Text('لا توجد عادات بعد.'))
              : ListView.builder(
                  itemCount: widget.habits.length,
                  itemBuilder: (ctx, i) {
                    final h = widget.habits[i];
                    final done = h['done'] == true;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: IconButton(
                          icon: Icon(
                            done ? Icons.check_circle : Icons.circle_outlined,
                            color: done ? Colors.green : null,
                          ),
                          onPressed: () => widget.onUpdate(() {
                            h['done'] = !done;
                            int st = (h['streak'] as int? ?? 0) + (h['done'] == true ? 1 : -1);
                            if (st < 0) st = 0;
                            h['streak'] = st;
                          }),
                        ),
                        title: Text(h['name'] ?? ''),
                        subtitle: Text('الالتزام: ${h['streak'] ?? 0} يوم'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => widget.onUpdate(() => widget.habits.removeAt(i)),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildGoals() {
    return Column(
      children: [
        _inputBar('أضف هدفاً جديداً...', () {
          final txt = _input.text.trim();
          if (txt.isEmpty) return;
          widget.onUpdate(() {
            widget.goals.add({'title': txt, 'progress': 0.0});
            _input.clear();
          });
        }),
        Expanded(
          child: widget.goals.isEmpty
              ? const Center(child: Text('لا توجد أهداف بعد.'))
              : ListView.builder(
                  itemCount: widget.goals.length,
                  itemBuilder: (ctx, i) {
                    final g = widget.goals[i];
                    final p = ((g['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g['title'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => widget.onUpdate(() => widget.goals.removeAt(i)),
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
                                      onPressed: () => widget.onUpdate(() {
                                        g['progress'] = (p - 0.1).clamp(0.0, 1.0);
                                      }),
                                      child: const Text('-10%'),
                                    ),
                                    TextButton(
                                      onPressed: () => widget.onUpdate(() {
                                        g['progress'] = (p + 0.1).clamp(0.0, 1.0);
                                      }),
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
                ),
        ),
      ],
    );
  }

  Widget _buildHealth() {
    const waterGoal = 8;
    final ratio = (widget.waterCups / waterGoal).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('شرب الماء اليومي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text('${widget.waterCups} / $waterGoal أكواب', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: ratio, minHeight: 10),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    FilledButton(
                      onPressed: () {
                        if (widget.waterCups < waterGoal) widget.onSetWater(widget.waterCups + 1);
                      },
                      child: const Text('إضافة كوب'),
                    ),
                    OutlinedButton(
                      onPressed: () => widget.onSetWater(0),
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
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('ساعات النوم اليوم', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text('${widget.sleepHours.toStringAsFixed(1)} ساعة', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Slider(
                  value: widget.sleepHours.clamp(0, 12),
                  min: 0,
                  max: 12,
                  divisions: 24,
                  label: widget.sleepHours.toStringAsFixed(1),
                  onChanged: (v) => widget.onSetSleep(v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFinance() {
    double income = 0;
    double expense = 0;
    for (final e in widget.finance) {
      final a = (e['amount'] as num?)?.toDouble() ?? 0;
      if (e['type'] == 'دخل') {
        income += a;
      } else {
        expense += a;
      }
    }
    final balance = income - expense;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _stat('الدخل', income.toStringAsFixed(2), Colors.green),
                  _stat('المصروف', expense.toStringAsFixed(2), Colors.red),
                  _stat('الصافي', balance.toStringAsFixed(2), widget.accent),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _input,
                  decoration: InputDecoration(
                    hintText: 'الوصف...',
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _amountInput,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: 'المبلغ',
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('مصروف'),
                selected: _financeType == 'مصروف',
                onSelected: (_) => setState(() => _financeType = 'مصروف'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('دخل'),
                selected: _financeType == 'دخل',
                onSelected: (_) => setState(() => _financeType = 'دخل'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  final title = _input.text.trim();
                  final amount = double.tryParse(_amountInput.text.trim()) ?? 0;
                  if (title.isEmpty || amount <= 0) return;
                  widget.onUpdate(() {
                    widget.finance.insert(0, {
                      'title': title,
                      'amount': amount,
                      'type': _financeType,
                    });
                    _input.clear();
                    _amountInput.clear();
                  });
                },
                child: const Text('إضافة'),
              ),
            ],
          ),
        ),
        Expanded(
          child: widget.finance.isEmpty
              ? const Center(child: Text('لا توجد معاملات مالية بعد.'))
              : ListView.builder(
                  itemCount: widget.finance.length,
                  itemBuilder: (ctx, i) {
                    final f = widget.finance[i];
                    final isIncome = f['type'] == 'دخل';
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: Icon(
                          isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                          color: isIncome ? Colors.green : Colors.red,
                        ),
                        title: Text(f['title'] ?? ''),
                        subtitle: Text('${f['type']} - ${((f['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => widget.onUpdate(() => widget.finance.removeAt(i)),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildNotes() {
    return Column(
      children: [
        _inputBar('اكتب ملاحظة جديدة...', () {
          final txt = _input.text.trim();
          if (txt.isEmpty) return;
          widget.onUpdate(() {
            widget.notes.insert(0, {
              'text': txt,
              'date': DateTime.now().toIso8601String().substring(0, 10),
            });
            _input.clear();
          });
        }),
        Expanded(
          child: widget.notes.isEmpty
              ? const Center(child: Text('لا توجد ملاحظات بعد.'))
              : ListView.builder(
                  itemCount: widget.notes.length,
                  itemBuilder: (ctx, i) {
                    final n = widget.notes[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        title: Text(n['text'] ?? ''),
                        subtitle: Text(n['date'] ?? ''),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => widget.onUpdate(() => widget.notes.removeAt(i)),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAlarms() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _addAlarm,
            icon: const Icon(Icons.add_alarm),
            label: const Text('إضافة منبه أو تنبيه جديد'),
          ),
        ),
        Expanded(
          child: widget.alarms.isEmpty
              ? const Center(child: Text('لا توجد منبهات بعد.'))
              : ListView.builder(
                  itemCount: widget.alarms.length,
                  itemBuilder: (ctx, i) {
                    final a = widget.alarms[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: const Icon(Icons.alarm),
                        title: Text(a['title'] ?? ''),
                        subtitle: Text('الوقت: ${a['time']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: a['enabled'] == true,
                              onChanged: (v) => widget.onUpdate(() => a['enabled'] = v),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => widget.onUpdate(() => widget.alarms.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildNotifications() {
    if (widget.notifications.isEmpty) {
      return const Center(child: Text('لا توجد إشعارات حالياً.'));
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => widget.onUpdate(() => widget.notifications.clear()),
              child: const Text('مسح جميع الإشعارات'),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: widget.notifications.length,
            itemBuilder: (ctx, i) {
              final n = widget.notifications[i];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: Text(n['title'] ?? ''),
                  subtitle: Text('${n['body'] ?? ''}\n${n['date'] ?? ''}'),
                ),
              );
            },
          ),
        ),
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
                const Text('خلفية التطبيق من الجهاز', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _pickWallpaper,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('اختيار صورة من الجهاز'),
                    ),
                    if (widget.wallpaperPath != null)
                      OutlinedButton(
                        onPressed: () => widget.onSetWallpaper(null),
                        child: const Text('إزالة الخلفية'),
                      ),
                  ],
                ),
                if (widget.wallpaperPath != null) ...[
                  const SizedBox(height: 10),
                  Text('شفافية الخلفية: ${(widget.wallpaperOpacity * 100).round()}%'),
                  Slider(
                    value: widget.wallpaperOpacity.clamp(0.05, 0.8),
                    min: 0.05,
                    max: 0.8,
                    onChanged: widget.onSetWallpaperOpacity,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            await widget.onResetAll();
          },
          icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
          label: const Text('مسح جميع البيانات المحلية', style: TextStyle(color: Colors.red)),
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
                      widget.onSave(
                        _name.text.trim(),
                        _email.text.trim(),
                        _bio.text.trim(),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم حفظ بيانات الحساب محلياً.')),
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
