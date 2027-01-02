import 'dart:io';

import 'package:file_selector/file_selector.dart' show openFile, XTypeGroup;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/cloud.dart';
import '../core/store.dart';
import '../core/util.dart';
import '../core/vcard.dart';
import 'common.dart';
import 'health_page.dart' show tr;

/// Linkbook (web routes['contact-vault'], life-app/index.html Linkbook section ~4268–4398).
/// Contacts are stored in users/{uid}/contactVault and need a signed-in account.
/// Port notes:
///  - "Import from phone": the web uses the browser contact picker when it exists and falls back to
///    a VCF file otherwise. The Dart app uses the VCF file path. The native contacts picker needs a
///    READ_CONTACTS permission in the Android project, which is not added yet.
///  - Export writes MyLifePro_Linkbook.vcf and shares it, so it can be opened in the phone's Contacts app.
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

  bool get _signedIn => widget.app.session != null;

  @override
  void initState() {
    super.initState();
    if (_signedIn) {
      Future.microtask(_load);
    } else {
      _status = tr('سجّل الدخول لمزامنة جهات اتصالك وحفظها مع حسابك.', 'Sign in to sync your contacts and keep them with your account.');
      _bad = true;
    }
  }

  void _setStatus(String s, {bool bad = false}) {
    if (!mounted) return;
    setState(() {
      _status = s;
      _bad = bad;
    });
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

  /// Web sorts by name with localeCompare(lang, base sensitivity).
  static List<Map<String, dynamic>> _sorted(List<Map<String, dynamic>> rows) {
    final out = List<Map<String, dynamic>>.from(rows);
    out.sort((a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase()));
    return out;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _status = '';
    });
    try {
      final s = await _session();
      final rows = _sorted(await Cloud.listContacts(s));
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _setStatus(tr('تعذر تحميل جهات الاتصال الآن. يرجى المحاولة مرة أخرى.', 'Could not load contacts right now. Please try again.'), bad: true);
    }
  }

  /// Web openEditor(): name plus phone or email is required; phone must have at least 5 digits.
  /// The dialog stays open when saving fails, as on the web.
  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    if (!_signedIn) {
      _setStatus(tr('سجّل الدخول أولاً.', 'Sign in first.'), bad: true);
      return;
    }
    final name = TextEditingController(text: existing?['name']?.toString() ?? '');
    final phone = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final email = TextEditingController(text: existing?['email']?.toString() ?? '');
    final company = TextEditingController(text: existing?['company']?.toString() ?? '');
    final notes = TextEditingController(text: existing?['notes']?.toString() ?? '');
    final id = existing?['id']?.toString() ?? uid();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        var busy = false;
        String? error;
        return StatefulBuilder(
          builder: (ctx, setD) => AlertDialog(
            title: Text(existing == null ? tr('إضافة جهة اتصال', 'Add contact') : tr('تعديل جهة اتصال', 'Edit contact')),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(error!, style: const TextStyle(color: Colors.red)),
                  ),
                TextField(controller: name, maxLength: 100, decoration: InputDecoration(labelText: tr('الاسم الكامل', 'Full name'))),
                TextField(controller: phone, maxLength: 40, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('رقم الهاتف', 'Phone number'))),
                TextField(controller: email, maxLength: 120, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: tr('البريد الإلكتروني', 'Email'))),
                TextField(controller: company, maxLength: 100, decoration: InputDecoration(labelText: tr('جهة العمل', 'Company'))),
                TextField(controller: notes, maxLength: 500, maxLines: 2, decoration: InputDecoration(labelText: tr('ملاحظات', 'Notes'))),
              ]),
            ),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        final n = name.text.trim();
                        final p = phone.text.trim();
                        final e = email.text.trim();
                        if (n.isEmpty || (p.isEmpty && e.isEmpty)) {
                          setD(() => error = tr('أدخل الاسم ورقم الهاتف أو البريد الإلكتروني.', 'Enter a name and phone number or email.'));
                          return;
                        }
                        if (p.isNotEmpty && normPhone(p).length < 5) {
                          setD(() => error = tr('رقم الهاتف غير صالح.', 'Invalid phone number.'));
                          return;
                        }
                        setD(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          final s = await _session();
                          await Cloud.saveContact(s, id, {
                            'name': n,
                            'phone': p,
                            'email': e,
                            'company': company.text.trim(),
                            'notes': notes.text.trim(),
                            'updatedAt': DateTime.now().millisecondsSinceEpoch,
                          });
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (_) {
                          setD(() {
                            busy = false;
                            error = tr('تعذر حفظ التغييرات الآن. يرجى المحاولة مرة أخرى.', 'Could not save changes right now. Please try again.');
                          });
                        }
                      },
                child: Text(tr('حفظ', 'Save')),
              ),
            ],
          ),
        );
      },
    );
    name.dispose();
    phone.dispose();
    email.dispose();
    company.dispose();
    notes.dispose();
    if (saved == true) {
      await _load();
      _setStatus(tr('تم حفظ جهة الاتصال بنجاح.', 'Contact saved successfully.'));
    }
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    final ok = await confirmDialog(
      context,
      tr('حذف جهة الاتصال', 'Delete contact'),
      tr('حذف جهة الاتصال من حسابك؟', 'Delete this contact from your account?'),
    );
    if (!ok) return;
    try {
      final s = await _session();
      await Cloud.deleteContact(s, c['id'].toString());
      await _load();
      _setStatus(tr('تم الحذف.', 'Deleted.'));
    } catch (_) {
      _setStatus(tr('تعذر تنفيذ العملية الآن. يرجى المحاولة مرة أخرى.', 'Unable to complete this action right now. Please try again.'), bad: true);
    }
  }

  /// Web importRows(): drops rows without name or phone/email, skips phone numbers already stored
  /// or repeated in the file, then saves the rest to the account.
  Future<void> _importRows(List<Map<String, String>> input) async {
    final cleanRows = input.map(cleanContact).where((c) => c['name']!.isNotEmpty && (c['phone']!.isNotEmpty || c['email']!.isNotEmpty)).toList();
    if (cleanRows.isEmpty) {
      throw tr('لم يتم العثور على جهات اتصال صالحة.', 'No valid contacts found.');
    }
    final seen = _rows.map((c) => normPhone((c['phone'] ?? '').toString())).where((n) => n.isNotEmpty).toSet();
    final fresh = <Map<String, String>>[];
    for (final c in cleanRows) {
      final n = normPhone(c['phone']!);
      if (n.isNotEmpty && seen.contains(n)) continue;
      if (n.isNotEmpty) seen.add(n);
      fresh.add(c);
    }
    if (fresh.isEmpty) {
      _setStatus(tr('كل الأرقام موجودة مسبقًا.', 'All numbers already exist.'));
      return;
    }
    final s = await _session();
    for (final c in fresh) {
      await Cloud.saveContact(s, uid(), {...c, 'updatedAt': DateTime.now().millisecondsSinceEpoch});
    }
    await _load();
    _setStatus(tr('تم استيراد جهات الاتصال إلى حسابك.', 'Contacts imported to your account.'));
  }

  Future<void> _importFile() async {
    if (!_signedIn) {
      _setStatus(tr('سجّل الدخول أولاً.', 'Sign in first.'), bad: true);
      return;
    }
    _setStatus(tr('اختر ملف VCF صادرًا من تطبيق جهات الاتصال.', 'Choose a VCF file exported from your Contacts app.'));
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'vCard', extensions: ['vcf', 'vcard'], mimeTypes: ['text/vcard', 'text/x-vcard']),
        ],
      );
      if (file == null) return;
      await _importRows(parseVcf(await file.readAsString()));
    } catch (e) {
      final msg = e is String ? e : (e is CloudException ? e.message : e.toString());
      _setStatus('${tr('تعذر الاستيراد: ', 'Import failed: ')}$msg', bad: true);
    }
  }

  /// Web exportVcf(): writes the whole Linkbook as one .vcf file and shares it.
  Future<void> _export() async {
    if (_rows.isEmpty) {
      _setStatus(tr('لا توجد جهات اتصال لتصديرها.', 'No contacts to export.'), bad: true);
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/MyLifePro_Linkbook.vcf');
      await file.writeAsString(buildVcf(_sorted(_rows)));
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/vcard')],
        subject: 'MyLifePro_Linkbook.vcf',
      );
      _setStatus(tr('تم إنشاء ملف VCF. افتحه من تطبيق جهات الاتصال لاستيراد الأرقام.',
          'VCF created. Open it with your Contacts app to import the numbers.'));
    } catch (_) {
      _setStatus(tr('تعذر تصدير الملف.', 'Could not export the file.'), bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? _rows
        : _rows
            .where((c) => ['name', 'phone', 'email', 'company', 'notes'].any((f) => (c[f] ?? '').toString().toLowerCase().contains(q)))
            .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('XAMIYDAY · PERSONAL DIRECTORY', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 4),
              Text(tr('دفتر الوصل', 'Linkbook'), style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(tr(
                'جهات اتصالك مرتبة ومحفوظة مع حسابك، ويمكن نقلها إلى تطبيق جهات الاتصال.',
                'Your contacts, organized and synced to your account, ready to export to your phone.',
              ), style: theme.textTheme.bodySmall),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Text('${_rows.length} ${tr('جهة اتصال محفوظة', 'saved contacts')}',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          FilledButton(onPressed: () => _openEditor(), child: Text('＋ ${tr('إضافة', 'Add')}')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _signedIn ? _importFile : () => _setStatus(tr('سجّل الدخول أولاً.', 'Sign in first.'), bad: true),
              child: Text(tr('استيراد من الهاتف', 'Import from phone'), textAlign: TextAlign.center),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: _export,
              child: Text(tr('تصدير إلى الهاتف', 'Export to phone'), textAlign: TextAlign.center),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (_signedIn) SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 8),
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_status, style: TextStyle(color: _bad ? Colors.red : Colors.green)),
          ),
        if (_loading) const LinearProgressIndicator(),
        if (_signedIn && !_loading && shown.isEmpty)
          EmptyState(_rows.isEmpty
              ? tr('لا توجد جهات اتصال بعد. أضف أول رقم.', 'No contacts yet. Add your first contact.')
              : tr('لا توجد نتائج مطابقة.', 'No matching contacts.')),
        for (final c in shown)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(_initial(c['name']))),
              title: Text((c['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if ((c['phone'] ?? '').toString().isNotEmpty) Text((c['phone']).toString(), textDirection: TextDirection.ltr),
                if ((c['email'] ?? '').toString().isNotEmpty) Text((c['email']).toString(), style: theme.textTheme.bodySmall),
                if ((c['company'] ?? '').toString().isNotEmpty) Text((c['company']).toString(), style: theme.textTheme.bodySmall),
                if ((c['notes'] ?? '').toString().isNotEmpty) Text((c['notes']).toString(), style: theme.textTheme.bodySmall),
              ]),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.edit_outlined), tooltip: tr('تعديل', 'Edit'), onPressed: () => _openEditor(c)),
                IconButton(icon: const Icon(Icons.close), tooltip: tr('حذف', 'Delete'), onPressed: () => _delete(c)),
              ]),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          tr(
            'تُحفظ جهات اتصالك بأمان مع حسابك لتبقى متاحة عند تسجيل الدخول.',
            'Your contacts are securely saved with your account and remain available when you sign in.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  static String _initial(dynamic name) {
    final t = (name ?? '').toString().trim();
    return t.isEmpty ? '?' : t.substring(0, 1).toUpperCase();
  }
}
