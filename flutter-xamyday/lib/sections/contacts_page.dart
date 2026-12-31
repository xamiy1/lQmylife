import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Linkbook (web routes['contact-vault']): contacts stored in users/{uid}/contactVault.
/// Requires a signed-in account; guests see a sign-in message.
/// Not ported yet: vCard/CSV import and export and the device contact picker.
class ContactVaultPage extends StatefulWidget {
  const ContactVaultPage({super.key, required this.app});
  final AppState app;
  @override
  State<ContactVaultPage> createState() => _ContactVaultPageState();
}

class _ContactVaultPageState extends State<ContactVaultPage> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = false;
  String _status = '';
  bool _bad = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (widget.app.session != null) Future.microtask(_load);
  }

  static String _initial(dynamic name) {
    final t = (name ?? '').toString().trim();
    return t.isEmpty ? '?' : t.substring(0, 1).toUpperCase();
  }

  String _errorText(Object e) {
    if (e is CloudException) {
      if (e.message == 'NETWORK') return tr('تعذر الاتصال. حاول مرة أخرى.', 'No connection. Try again.');
      if (e.message == 'SESSION_EXPIRED') return tr('انتهت الجلسة. سجّل الدخول من جديد.', 'Session expired. Sign in again.');
      return e.message;
    }
    return tr('حدث خطأ غير متوقع.', 'Unexpected error.');
  }

  /// Refreshes the ID token when needed and keeps the stored session up to date.
  Future<CloudSession> _session() async {
    final s = widget.app.session;
    if (s == null) throw CloudException('SESSION_EXPIRED');
    final fresh = await Cloud.fresh(s);
    widget.app.session = fresh;
    await Store.writeSession(fresh.toJson());
    return fresh;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _status = '';
    });
    try {
      final s = await _session();
      final rows = await Cloud.listContacts(s);
      rows.sort((a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase()));
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _bad = true;
        _status = _errorText(e);
      });
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(text: existing?['name']?.toString() ?? '');
    final phone = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final email = TextEditingController(text: existing?['email']?.toString() ?? '');
    final company = TextEditingController(text: existing?['company']?.toString() ?? '');
    final notes = TextEditingController(text: existing?['notes']?.toString() ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? tr('إضافة جهة اتصال', 'Add contact') : tr('تعديل جهة اتصال', 'Edit contact')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: tr('الاسم', 'Name'))),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('الهاتف', 'Phone'))),
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: tr('البريد', 'Email'))),
            TextField(controller: company, decoration: InputDecoration(labelText: tr('الشركة', 'Company'))),
            TextField(controller: notes, maxLines: 3, decoration: InputDecoration(labelText: tr('ملاحظات', 'Notes'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ', 'Save'))),
        ],
      ),
    );
    final nameText = name.text.trim();
    final data = {
      'name': nameText,
      'phone': phone.text.trim(),
      'email': email.text.trim(),
      'company': company.text.trim(),
      'notes': notes.text.trim(),
    };
    name.dispose();
    phone.dispose();
    email.dispose();
    company.dispose();
    notes.dispose();
    if (saved != true) return;
    if (nameText.isEmpty) {
      if (mounted) showToast(context, tr('الاسم مطلوب', 'Name is required'));
      return;
    }
    final id = existing?['id']?.toString() ?? uid();
    if (!mounted) return;
    try {
      final s = await _session();
      await Cloud.saveContact(s, id, {...data, 'updatedAt': DateTime.now().millisecondsSinceEpoch});
      await _load();
      if (mounted) showToast(context, tr('تم الحفظ', 'Saved'));
    } catch (e) {
      if (mounted) showToast(context, _errorText(e));
    }
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    final ok = await confirmDialog(context, tr('حذف', 'Delete'), tr('هل تريد حذف جهة الاتصال؟', 'Delete this contact?'));
    if (!ok) return;
    try {
      final s = await _session();
      await Cloud.deleteContact(s, c['id'].toString());
      await _load();
    } catch (e) {
      if (mounted) showToast(context, _errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = widget.app.session != null;
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? _rows
        : _rows.where((c) => ['name', 'phone', 'email', 'company', 'notes']
            .any((f) => (c[f] ?? '').toString().toLowerCase().contains(q))).toList();
    return Stack(children: [
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('دفتر الوصل', 'Linkbook'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('${_rows.length} ${tr('جهة اتصال محفوظة', 'saved contacts')}'),
          const SizedBox(height: 12),
          if (!signedIn)
            EmptyState(tr('سجّل الدخول بحسابك لاستخدام دفتر الوصل ومزامنته.', 'Sign in to use and sync your Linkbook.'))
          else ...[
            SearchField(onChanged: (v) => setState(() => _query = v)),
            const SizedBox(height: 8),
            if (_status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_status, style: TextStyle(color: _bad ? Colors.red : Colors.green)),
              ),
            if (_loading) const LinearProgressIndicator(),
            if (!_loading && shown.isEmpty)
              EmptyState(_rows.isEmpty
                  ? tr('لا توجد جهات اتصال بعد. أضف أول رقم.', 'No contacts yet. Add the first one.')
                  : tr('لا توجد نتائج مطابقة.', 'No matching contacts.')),
            for (final c in shown)
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text(_initial(c['name']))),
                  title: Text((c['name'] ?? '').toString()),
                  subtitle: Text([
                    if ((c['phone'] ?? '').toString().isNotEmpty) c['phone'].toString(),
                    if ((c['email'] ?? '').toString().isNotEmpty) c['email'].toString(),
                    if ((c['company'] ?? '').toString().isNotEmpty) c['company'].toString(),
                  ].join(' · ')),
                  onTap: () => _openEditor(c),
                  trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(c)),
                ),
              ),
          ],
        ],
      ),
      if (signedIn)
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton(
            onPressed: () => _openEditor(),
            child: const Icon(Icons.add),
          ),
        ),
    ]);
  }
}
