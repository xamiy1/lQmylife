import 'package:flutter/material.dart';

void main() {
  runApp(const DailyLifeApp());
}

class DailyLifeApp extends StatelessWidget {
  const DailyLifeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'تنظيم الحياة اليومية',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1F4B99),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomePage(),
      ),
    );
  }
}

class TaskItem {
  String title;
  bool done;
  TaskItem({required this.title, this.done = false});
}

class HabitItem {
  String name;
  bool doneToday;
  int streak;
  HabitItem({required this.name, this.doneToday = false, this.streak = 0});
}

class NoteItem {
  String text;
  DateTime createdAt;
  NoteItem({required this.text, required this.createdAt});
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tabIndex = 0;

  final List<TaskItem> _tasks = [];
  final List<HabitItem> _habits = [];
  final List<NoteItem> _notes = [];

  final TextEditingController _inputController = TextEditingController();

  void _addCurrentItem() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      if (_tabIndex == 0) {
        _tasks.add(TaskItem(title: text));
      } else if (_tabIndex == 1) {
        _habits.add(HabitItem(name: text));
      } else {
        _notes.add(NoteItem(text: text, createdAt: DateTime.now()));
      }
      _inputController.clear();
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['المهام اليومية', 'العادات اليومية', 'الملاحظات'];
    final hints = ['أضف مهمة جديدة...', 'أضف عادة جديدة...', 'اكتب ملاحظة...'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    onSubmitted: (_) => _addCurrentItem(),
                    decoration: InputDecoration(
                      hintText: hints[_tabIndex],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addCurrentItem,
                  child: const Text('إضافة'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildCurrentList(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            label: 'المهام',
          ),
          NavigationDestination(
            icon: Icon(Icons.repeat),
            label: 'العادات',
          ),
          NavigationDestination(
            icon: Icon(Icons.note_outlined),
            label: 'الملاحظات',
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentList() {
    if (_tabIndex == 0) {
      if (_tasks.isEmpty) {
        return const Center(child: Text('لا توجد مهام بعد.'));
      }
      return ListView.builder(
        itemCount: _tasks.length,
        itemBuilder: (context, index) {
          final task = _tasks[index];
          return ListTile(
            leading: Checkbox(
              value: task.done,
              onChanged: (v) => setState(() => task.done = v ?? false),
            ),
            title: Text(
              task.title,
              style: TextStyle(
                decoration: task.done ? TextDecoration.lineThrough : null,
              ),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _tasks.removeAt(index)),
            ),
          );
        },
      );
    }

    if (_tabIndex == 1) {
      if (_habits.isEmpty) {
        return const Center(child: Text('لا توجد عادات بعد.'));
      }
      return ListView.builder(
        itemCount: _habits.length,
        itemBuilder: (context, index) {
          final habit = _habits[index];
          return ListTile(
            leading: IconButton(
              icon: Icon(
                habit.doneToday ? Icons.check_circle : Icons.circle_outlined,
                color: habit.doneToday ? Colors.green : null,
              ),
              onPressed: () => setState(() {
                habit.doneToday = !habit.doneToday;
                habit.streak += habit.doneToday ? 1 : -1;
                if (habit.streak < 0) habit.streak = 0;
              }),
            ),
            title: Text(habit.name),
            subtitle: Text('الالتزام: ${habit.streak} يوم'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _habits.removeAt(index)),
            ),
          );
        },
      );
    }

    if (_notes.isEmpty) {
      return const Center(child: Text('لا توجد ملاحظات بعد.'));
    }
    return ListView.builder(
      itemCount: _notes.length,
      itemBuilder: (context, index) {
        final note = _notes[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            title: Text(note.text),
            subtitle: Text(
              '${note.createdAt.year}-${note.createdAt.month.toString().padLeft(2, '0')}-${note.createdAt.day.toString().padLeft(2, '0')}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _notes.removeAt(index)),
            ),
          ),
        );
      },
    );
  }
}
