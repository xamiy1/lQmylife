import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';
import 'life_completion.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.app});
  final AppState app;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  String _period = 'all';
  final TextEditingController _body = TextEditingController();
  String _query = '';

  void _add() {
    final v = _body.text.trim();
    if (v.isEmpty) return showToast(context, I18n.t('write_note'));
    (widget.app.db['notes'] as List).insert(0, {
      'id': uid(),
      'body': v,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
    _body.clear();
    widget.app.save();
    setState(() {});
    showToast(context, I18n.t('noteAdded'));
  }

  Future<void> _delete(Map<String, dynamic> n) async {
    final ok = await confirmDialog(context, I18n.t('delete'), I18n.t('deleteConfirm'));
    if (!ok) return;
    (widget.app.db['notes'] as List).removeWhere((x) => x is Map && x['id'] == n['id']);
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = filterList(listOf(widget.app.db, 'notes'), _query, ['body'])
        .where((x) => inLifePeriod(x['created'], _period))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('notes'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 6),
        LifePeriodPicker(value: _period, onChanged: (v) => setState(() => _period = v)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _body,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(hintText: I18n.t('new_note'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                FilledButton(onPressed: _add, child: Text(I18n.t('add'))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty) EmptyState(I18n.t('no_notes')),
        for (final n in items)
          Card(
            child: ListTile(
              title: Text(n['body'].toString()),
              subtitle: Text(formatDateTime((n['created'] ?? 0) as int)),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _delete(n)),
            ),
          ),
      ],
    );
  }
}
