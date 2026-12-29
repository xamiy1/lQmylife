import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LifeOrganizerApp());
}

class LifeOrganizerApp extends StatelessWidget {
  const LifeOrganizerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'تنظيم الحياة اليومية',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1F4B99),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1F4B99),
        brightness: Brightness.dark,
      ),
      home: const SplashGate(),
    );
  }
}

/// Animated 5-second splash screen.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _bar;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 5))
      ..forward();
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _bar = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0, 1, curve: Curves.linear)),
    );
    Timer(const Duration(seconds: 5), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade800, Colors.indigo.shade900],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: _scale,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white.withOpacity(0.4), width: 1),
                  ),
                  child: const Icon(Icons.check_circle_outline,
                      size: 48, color: Colors.white),
                ),
              ),
              const SizedBox(height: 18),
              const Text('تنظيم الحياة اليومية',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('مساحتك الهادئة لترتيب يومك',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 22),
              SizedBox(
                width: 190,
                height: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedBuilder(
                    animation: _bar,
                    builder: (ctx, _) => LinearProgressIndicator(
                      value: _bar.value,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _darkMode = false;
  Color _accent = const Color(0xFF1F4B99);
  int _wallpaperIndex = 0;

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

  int _section = 0;
  String _query = '';
  String _taskFilter = 'الكل';
  String _taskPriority = 'متوسطة';
  String _financeType = 'مصروف';

  final TextEditingController _input = TextEditingController();
  final TextEditingController _amountInput = TextEditingController();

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

  static const _gradients = [
    [Color(0xFF1F4B99), Color(0xFF0F172A)],
    [Color(0xFF0F766E), Color(0xFF064E3B)],
    [Color(0xFF6D28D9), Color(0xFF1E1B4B)],
    [Color(0xFFB45309), Color(0xFF7C2D12)],
    [Color(0xFFBE123C), Color(0xFF4C0519)],
    [Color(0xFF0EA5E9), Color(0xFF082F49)],
  ];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ));
    Timer.periodic(const Duration(seconds: 15), (_) => _checkAlarms());
  }

  @override
  void dispose() {
    _input.dispose();
    _amountInput.dispose();
    super.dispose();
  }

  void _apply() => setState(() {});

  void _pushNotification(String title, String body) {
    _notifications.insert(0, {
      'title': title,
      'body': body,
      'date': DateTime.now().toIso8601String().substring(0, 16).replaceFirst('T', ' '),
    });
  }

  void _checkAlarms() {
    final now = DateTime.now();
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final stamp = '${now.toIso8601String().substring(0, 10)}-$hhmm';
    bool changed = false;
    for (final a in _alarms) {
      if (a['enabled'] == true && a['time'] == hhmm && a['last'] != stamp) {
        a['last'] = stamp;
        changed = true;
        _playTone(a['tone'] ?? 'classic');
        _pushNotification('منبه: ${a['title']}', 'حان الوقت المحدد $hhmm');
      }
    }
    if (changed) _apply();
  }

  void _playTone(String tone) {
    if (tone == 'soft') {
      HapticFeedback.lightImpact();
      SystemSound.play(SystemSoundType.click);
    } else if (tone == 'strong') {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    } else {
      SystemSound.play(SystemSoundType.click);
    }
  }

  void _selectSection(int idx, {bool closeDrawer = false}) {
    setState(() => _section = idx);
    _query = '';
    if (closeDrawer && mounted) Navigator.of(context).pop();
  }

  Future<void> _addAlarm() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null) return;
    final formatted =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (!mounted) return;
    String tone = 'classic';
    final label = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة منبه / تنبيه'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: label,
                decoration: const InputDecoration(
                  labelText: 'عنوان المنبه',
                  hintText: 'مثال: شرب الماء أو وقت النوم',
                ),
              ),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerRight, child: Text('نغمة التنبيه')),
              StatefulBuilder(
                builder: (c, set) => Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('تنبيه كلاسيكي'),
                      value: 'classic',
                      groupValue: tone,
                      onChanged: (v) { tone = v!; set(() {}); },
                    ),
                    RadioListTile<String>(
                      title: const Text('نغمة هادئة'),
                      value: 'soft',
                      groupValue: tone,
                      onChanged: (v) { tone = v!; set(() {}); },
                    ),
                    RadioListTile<String>(
                      title: const Text('رنين قوي'),
                      value: 'strong',
                      groupValue: tone,
                      onChanged: (v) { tone = v!; set(() {}); },
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _playTone(tone),
                child: const Text('تجربة النغمة'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final title = label.text.trim().isEmpty ? 'منبه $formatted' : label.text.trim();
      setState(() {
        _alarms.add({'title': title, 'time': formatted, 'enabled': true, 'tone': tone, 'last': ''});
        _pushNotification('تمت إضافة منبه', '$title عند الساعة $formatted');
      });
    }
    label.dispose();
  }

  Widget _buildWallpaper() {
    final g = _gradients[_wallpaperIndex % _gradients.length];
    return Positioned.fill(
      child: Opacity(
        opacity: 0.16,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: g, begin: Alignment.topRight, end: Alignment.bottomLeft),
          ),
        ),
      ),
    );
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

  Widget _topControls() {
    if (_section > 4) return const SizedBox.shrink();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'بحث...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _roundButton(Icons.add, () => _onAddPressed()),
            const SizedBox(width: 8),
            _roundButton(Icons.filter_alt_outlined, () => _onFilterPressed()),
          ],
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  void _onAddPressed() {
    switch (_section) {
      case 0:
        final txt = _input.text.trim();
        if (txt.isEmpty) return;
        setState(() {
          _tasks.add({'title': txt, 'priority': _taskPriority, 'done': false});
          _input.clear();
        });
        break;
      case 1:
        final txt = _input.text.trim();
        if (txt.isEmpty) return;
        setState(() {
          _habits.add({'name': txt, 'done': false, 'streak': 0});
          _input.clear();
        });
        break;
      case 2:
        final txt = _input.text.trim();
        if (txt.isEmpty) return;
        setState(() {
          _goals.add({'title': txt, 'progress': 0.0});
          _input.clear();
        });
        break;
      case 3:
        if (_waterCups < 8) setState(() => _waterCups++);
        break;
      case 4:
        final title = _input.text.trim();
        final amount = double.tryParse(_amountInput.text.trim()) ?? 0;
        if (title.isEmpty || amount <= 0) return;
        setState(() {
          _finance.insert(0, {'title': title, 'amount': amount, 'type': _financeType});
          _input.clear();
          _amountInput.clear();
        });
        break;
      case 5:
        final txt = _input.text.trim();
        if (txt.isEmpty) return;
        setState(() {
          _notes.insert(0, {'text': txt, 'date': DateTime.now().toIso8601String().substring(0, 10)});
          _input.clear();
        });
        break;
      case 6:
        _addAlarm();
        break;
    }
  }

  void _onFilterPressed() {
    final opts = _section == 0
        ? ['الكل', 'عالية', 'متوسطة', 'منخفضة']
        : _section == 4
            ? ['الكل', 'دخل', 'مصروف']
            : _section == 1
                ? ['الكل', 'منجزة', 'غير منجزة']
                : ['الكل'];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          shrinkWrap: true,
          children: opts.map((o) {
            return ListTile(
              title: Text(o),
              selected: _taskFilter == o,
              onTap: () {
                setState(() => _taskFilter = o);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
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
        return _buildAccount();
      default:
        return _buildSettings();
    }
  }

  Widget _buildTasks() {
    final filtered = _tasks.where((t) {
      final mq = _query.isEmpty || (t['title'] ?? '').toLowerCase().contains(_query);
      final mf = _taskFilter == 'الكل' || t['priority'] == _taskFilter;
      return mq && mf;
    }).toList();
    return Column(
      children: [
        _inputBar('أضف مهمة جديدة...', () => _onAddPressed()),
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
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد مهام بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final t = filtered[i];
                    final realIndex = _tasks.indexOf(t);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: Checkbox(
                          value: t['done'] == true,
                          onChanged: (v) => setState(() => t['done'] = v ?? false),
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
                          onPressed: () => setState(() => _tasks.removeAt(realIndex)),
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
    final filtered = _habits.where((h) {
      final mq = _query.isEmpty || (h['name'] ?? '').toLowerCase().contains(_query);
      final mf = _taskFilter == 'الكل' ||
          (_taskFilter == 'منجزة' && h['done'] == true) ||
          (_taskFilter == 'غير منجزة' && h['done'] != true);
      return mq && mf;
    }).toList();
    return Column(
      children: [
        _inputBar('أضف عادة يومية...', () => _onAddPressed()),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد عادات بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final h = filtered[i];
                    final done = h['done'] == true;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: IconButton(
                          icon: Icon(done ? Icons.check_circle : Icons.circle_outlined,
                              color: done ? Colors.green : null),
                          onPressed: () => setState(() {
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
                          onPressed: () => setState(() => _habits.remove(h)),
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
    final filtered = _goals.where((g) =>
        _query.isEmpty || (g['title'] ?? '').toLowerCase().contains(_query)).toList();
    return Column(
      children: [
        _inputBar('أضف هدفاً جديداً...', () => _onAddPressed()),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد أهداف بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final g = filtered[i];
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
                                  child: Text(g['title'] ?? '',
                                      style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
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
                                      onPressed: () => setState(
                                          () => g['progress'] = (p - 0.1).clamp(0.0, 1.0)),
                                      child: const Text('-10%'),
                                    ),
                                    TextButton(
                                      onPressed: () => setState(
                                          () => g['progress'] = (p + 0.1).clamp(0.0, 1.0)),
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
    final ratio = (_waterCups / waterGoal).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('شرب الماء اليومي',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text('$_waterCups / $waterGoal أكواب',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: ratio, minHeight: 10),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    FilledButton(
                      onPressed: () => setState(() {
                        if (_waterCups < waterGoal) _waterCups++;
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
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('ساعات النوم اليوم',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text('${_sleepHours.toStringAsFixed(1)} ساعة',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Slider(
                  value: _sleepHours.clamp(0, 12),
                  min: 0,
                  max: 12,
                  divisions: 24,
                  label: _sleepHours.toStringAsFixed(1),
                  onChanged: (v) => setState(() => _sleepHours = v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFinance() {
    double income = 0, expense = 0;
    for (final e in _finance) {
      final a = (e['amount'] as num?)?.toDouble() ?? 0;
      if (e['type'] == 'دخل') income += a; else expense += a;
    }
    final balance = income - expense;
    final filtered = _finance.where((f) {
      final mq = _query.isEmpty || (f['title'] ?? '').toLowerCase().contains(_query);
      final mf = _taskFilter == 'الكل' || f['type'] == _taskFilter;
      return mq && mf;
    }).toList();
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
                  _stat('الصافي', balance.toStringAsFixed(2), _accent),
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
              FilledButton(onPressed: () => _onAddPressed(), child: const Text('إضافة')),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد معاملات مالية بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final f = filtered[i];
                    final isIncome = f['type'] == 'دخل';
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: Icon(isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                            color: isIncome ? Colors.green : Colors.red),
                        title: Text(f['title'] ?? ''),
                        subtitle: Text(
                            '${f['type']} - ${((f['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}'),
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
    final filtered = _notes.where((n) =>
        _query.isEmpty || (n['text'] ?? '').toLowerCase().contains(_query)).toList();
    return Column(
      children: [
        _inputBar('اكتب ملاحظة جديدة...', () => _onAddPressed()),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد ملاحظات بعد.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final n = filtered[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        title: Text(n['text'] ?? ''),
                        subtitle: Text(n['date'] ?? ''),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => _notes.remove(n)),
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
          child: _alarms.isEmpty
              ? const Center(child: Text('لا توجد منبهات بعد.'))
              : ListView.builder(
                  itemCount: _alarms.length,
                  itemBuilder: (ctx, i) {
                    final a = _alarms[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: const Icon(Icons.alarm),
                        title: Text(a['title'] ?? ''),
                        subtitle: Text('الوقت: ${a['time']} · النغمة: ${_toneName(a['tone'])}'),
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
                ),
        ),
      ],
    );
  }

  String _toneName(String? t) {
    if (t == 'soft') return 'نغمة هادئة';
    if (t == 'strong') return 'رنين قوي';
    return 'تنبيه كلاسيكي';
  }

  Widget _buildNotifications() {
    if (_notifications.isEmpty) {
      return const Center(child: Text('لا توجد إشعارات حالياً.'));
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => setState(() => _notifications.clear()),
              child: const Text('مسح جميع الإشعارات'),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _notifications.length,
            itemBuilder: (ctx, i) {
              final n = _notifications[i];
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

  Widget _buildAccount() {
    final name = TextEditingController(text: _userName);
    final email = TextEditingController(text: _userEmail);
    final bio = TextEditingController(text: _userBio);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'الاسم الكامل',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bio,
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
                      setState(() {
                        _userName = name.text.trim();
                        _userEmail = email.text.trim();
                        _userBio = bio.text.trim();
                        _pushNotification('تم تحديث الحساب', 'تم حفظ بيانات ملفك الشخصي محلياً.');
                      });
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
            value: _darkMode,
            onChanged: (v) => setState(() => _darkMode = v),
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
                    final selected = c.value == _accent.value;
                    return InkWell(
                      onTap: () => setState(() => _accent = c),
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
                const Text('تدرّج لوني مدمج (يظهر بشفافية خلف المحتوى)'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: List.generate(_gradients.length, (i) {
                    final g = _gradients[i];
                    final selected = i == _wallpaperIndex;
                    return InkWell(
                      onTap: () => setState(() => _wallpaperIndex = i),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: g),
                          shape: BoxShape.circle,
                          border: selected ? Border.all(width: 3, color: Colors.black87) : null,
                        ),
                      ),
                    );
                  }),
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
                const Text('نغمة التنبيه الافتراضية', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                DropdownButton<String>(
                  isExpanded: true,
                  value: 'classic',
                  items: const [
                    DropdownMenuItem(value: 'classic', child: Text('تنبيه كلاسيكي')),
                    DropdownMenuItem(value: 'soft', child: Text('نغمة هادئة')),
                    DropdownMenuItem(value: 'strong', child: Text('رنين قوي')),
                  ],
                  onChanged: (_) {},
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () => _playTone('classic'),
                  icon: const Icon(Icons.volume_up),
                  label: const Text('تجربة النغمة'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _tasks.clear();
            _habits.clear();
            _goals.clear();
            _notes.clear();
            _finance.clear();
            _alarms.clear();
            _notifications.clear();
            _waterCups = 0;
            _sleepHours = 0;
            _userName = '';
            _userEmail = '';
            _userBio = '';
          }),
          icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
          label: const Text('مسح جميع البيانات المحلية', style: TextStyle(color: Colors.red)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accent,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Colors.white,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: _accent,
        brightness: Brightness.dark,
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          key: _scaffoldKey,
          appBar: AppBar(
            title: Text(_titles[_section]),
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
          drawer: Drawer(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                UserAccountsDrawerHeader(
                  accountName: Text(_userName.isEmpty ? 'حسابي المحلي' : _userName),
                  accountEmail: Text(_userEmail.isEmpty
                      ? 'تخزين محلي داخل الجهاز'
                      : _userEmail),
                  currentAccountPicture: CircleAvatar(
                    child: Text(_userName.isEmpty ? 'ح' : _userName[0],
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                  decoration: BoxDecoration(color: _accent),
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
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              _buildWallpaper(),
              Column(
                children: [
                  _topControls(),
                  Expanded(child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: KeyedSubtree(
                      key: ValueKey(_section),
                      child: _buildContent(),
                    ),
                  )),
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
              NavigationDestination(
                  icon: Icon(Icons.account_balance_wallet_outlined), label: 'المالية'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _drawerTile(int idx, IconData icon, String label) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      selected: _section == idx,
      onTap: () {
        setState(() => _section = idx);
        _query = '';
        _scaffoldKey.currentState?.closeEndDrawer();
      },
    );
  }
}
