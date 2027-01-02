// HTML playground and projects, ported from the web's routes['html-playground'] and routes['html-projects'].
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_state.dart';
import '../core/html_code.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import 'common.dart';

// The web keeps the selected tab (htmlTab) across visits; so does this.
String _htmlTab = 'html';

class HtmlPlaygroundPage extends StatefulWidget {
  const HtmlPlaygroundPage({super.key, required this.app});
  final AppState app;

  @override
  State<HtmlPlaygroundPage> createState() => _HtmlPlaygroundPageState();
}

class _HtmlPlaygroundPageState extends State<HtmlPlaygroundPage> {
  final WebViewController _web = WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted);
  late final TextEditingController _editor;
  late final TextEditingController _name;
  Timer? _debounce;

  Map<String, dynamic> get _db => widget.app.db;

  @override
  void initState() {
    super.initState();
    _editor = TextEditingController(text: _tabText(_htmlTab));
    _name = TextEditingController(text: (htmlState(_db)['currentName'] ?? '').toString());
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _writeEditor();
    widget.app.save();
    _editor.dispose();
    _name.dispose();
    super.dispose();
  }

  String _tabText(String tab) {
    final c = currentCode(_db);
    return tab == 'html' ? c.html : tab == 'css' ? c.css : c.js;
  }

  void _writeTab(String tab, String text) {
    final cc = htmlState(_db)['currentCode'] as Map<String, dynamic>;
    cc[tab] = text;
  }

  void _writeEditor() => _writeTab(_htmlTab, _editor.text);

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () => widget.app.save());
  }

  void _switchTab(String tab) {
    _writeEditor();
    widget.app.save();
    _htmlTab = tab;
    _editor.text = _tabText(tab);
    setState(() {});
    _run();
  }

  void _run() {
    _writeEditor();
    final lang = I18n.lang;
    _web.loadHtmlString(buildPreviewDocument(
      currentCode(_db),
      lang: lang,
      dir: I18n.ar ? 'rtl' : 'ltr',
    ));
  }

  void _saveProject() {
    _writeEditor();
    final name = _name.text.trim().isEmpty ? 'Project' : _name.text.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    final projects = htmlState(_db)['projects'] as List;
    projects.insert(0, {
      'id': uid(),
      'name': name,
      'code': currentCode(_db).toMap(),
      'created': now,
      'updated': now,
    });
    if (projects.length > htmlMaxProjects) projects.removeRange(htmlMaxProjects, projects.length);
    htmlState(_db)['currentName'] = name;
    widget.app.save();
    showToast(context, name);
  }

  Future<void> _export() async {
    _writeEditor();
    final name = exportFileName((htmlState(_db)['currentName'] ?? '').toString().isEmpty
        ? 'MyLife-Project'
        : htmlState(_db)['currentName'].toString());
    try {
      final doc = buildExportDocument(currentCode(_db), name, lang: I18n.lang, dir: I18n.ar ? 'rtl' : 'ltr');
      final location = await getSaveLocation(
        suggestedName: '$name.html',
        acceptedTypeGroups: const [XTypeGroup(label: 'HTML', extensions: ['html'], mimeTypes: ['text/html'])],
      );
      if (location == null) return;
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(doc)),
        mimeType: 'text/html',
        name: '$name.html',
      );
      await file.saveTo(location.path);
      if (mounted) showToast(context, I18n.t('hp_file_saved'));
    } catch (_) {
      if (mounted) showToast(context, I18n.t('hp_download_failed'));
    }
  }

  Future<void> _import() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'HTML', extensions: ['html', 'htm'], mimeTypes: ['text/html']),
      ],
    );
    if (file == null) return;
    try {
      final parsed = parseImportedHtml(await file.readAsString(), file.name);
      htmlState(_db)['currentCode'] = parsed.code.toMap();
      htmlState(_db)['currentName'] = parsed.name;
      widget.app.save();
      _name.text = parsed.name;
      _editor.text = _tabText(_htmlTab);
      setState(() {});
      _run();
    } catch (_) {
      if (mounted) showToast(context, I18n.t('hp_import_failed'));
    }
  }

  Future<void> _clearTab() async {
    final ok = await confirmDialog(context, I18n.t('delete'), I18n.t('deleteConfirm'));
    if (!ok) return;
    _writeTab(_htmlTab, '');
    widget.app.save();
    _editor.text = '';
    setState(() {});
    _run();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('html_playground'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          decoration: InputDecoration(labelText: I18n.t('hp_name'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
          onChanged: (v) {
            htmlState(_db)['currentName'] = v.trim().isEmpty ? 'Project' : v.trim();
            _scheduleSave();
          },
        ),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'html', label: Text('HTML')),
            ButtonSegment(value: 'css', label: Text('CSS')),
            ButtonSegment(value: 'js', label: Text('JS')),
          ],
          selected: {_htmlTab},
          onSelectionChanged: (s) => _switchTab(s.first),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _editor,
          minLines: 8,
          maxLines: 14,
          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onChanged: (v) {
            _writeTab(_htmlTab, v);
            _scheduleSave();
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(onPressed: _run, icon: const Icon(Icons.play_arrow), label: Text(I18n.t('hp_run'))),
            OutlinedButton(onPressed: _saveProject, child: Text(I18n.t('save'))),
            OutlinedButton(onPressed: _export, child: Text(I18n.t('hp_export'))),
            OutlinedButton(onPressed: _import, child: Text(I18n.t('hp_import'))),
            OutlinedButton(onPressed: _clearTab, child: Text(I18n.t('hp_clear'))),
          ],
        ),
        const SizedBox(height: 12),
        Text(I18n.t('hp_preview'), style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Container(
          height: 320,
          decoration: BoxDecoration(border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: WebViewWidget(controller: _web),
        ),
      ],
    );
  }
}

class HtmlProjectsPage extends StatefulWidget {
  const HtmlProjectsPage({super.key, required this.app});
  final AppState app;

  @override
  State<HtmlProjectsPage> createState() => _HtmlProjectsPageState();
}

class _HtmlProjectsPageState extends State<HtmlProjectsPage> {
  AppState get _app => widget.app;

  void _openPlayground() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(I18n.t('html_playground'))),
          body: Padding(
            padding: const EdgeInsets.all(8),
            child: HtmlPlaygroundPage(app: _app),
          ),
        ),
      ),
    );
  }

  void _newProject() {
    htmlState(_app.db)['currentCode'] = {'html': '<h1>Hello</h1>', 'css': '', 'js': ''};
    htmlState(_app.db)['currentName'] = 'Project';
    _htmlTab = 'html';
    _app.save();
    _openPlayground();
  }

  void _open(Map<String, dynamic> p) {
    htmlState(_app.db)['currentCode'] = Map<String, dynamic>.from(p['code'] as Map);
    htmlState(_app.db)['currentName'] = p['name'];
    _htmlTab = 'html';
    _app.save();
    _openPlayground();
  }

  Future<void> _delete(Map<String, dynamic> p) async {
    final ok = await confirmDialog(context, I18n.t('delete'), '${I18n.t('delete')} "${p['name']}"?');
    if (!ok) return;
    (htmlState(_app.db)['projects'] as List).removeWhere((x) => x is Map && x['id'] == p['id']);
    _app.save();
    setState(() {});
  }

  Future<void> _deleteAll() async {
    final count = htmlProjects(_app.db).length;
    if (count == 0) return;
    final ok = await confirmDialog(context, I18n.t('hp_delete_all'), '${I18n.t('hp_delete_all')} ($count)?');
    if (!ok) return;
    (htmlState(_app.db)['projects'] as List).clear();
    _app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final projects = htmlProjects(_app.db);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('html_projects'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            title: Text(I18n.t('hp_total')),
            trailing: Text('${projects.length}',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(onPressed: _newProject, icon: const Icon(Icons.add), label: Text(I18n.t('hp_new'))),
            OutlinedButton(onPressed: _deleteAll, child: Text(I18n.t('hp_delete_all'))),
          ],
        ),
        const SizedBox(height: 12),
        if (projects.isEmpty)
          EmptyState(I18n.t('hp_no_projects'))
        else
          for (final p in projects)
            Card(
              child: ListTile(
                title: Text(p['name'].toString()),
                subtitle: Text(formatDateTime((p['updated'] ?? p['created'] ?? 0) as int)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(onPressed: () => _open(p), child: Text(I18n.t('hp_open'))),
                    IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
