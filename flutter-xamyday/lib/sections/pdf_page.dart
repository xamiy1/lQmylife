// PDF reader and library, ported from the web routes pdf-reader and pdf-library.
// Rendering: pdfx. Upload: file_selector. Limit 25 MB like the web.
import 'dart:math';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../core/app_state.dart';
import '../core/fit_data.dart';
import '../core/i18n.dart';
import '../core/pdf_store.dart';
import '../core/pdf_tips.dart';
import '../core/util.dart';
import 'common.dart';
import 'tips_card.dart';

const int _maxPdfBytes = 25 * 1024 * 1024;

List<dynamic> _pdfRaw(AppState app) {
  if (app.db['pdfs'] is! List) app.db['pdfs'] = <dynamic>[];
  return app.db['pdfs'] as List;
}

List<Map<String, dynamic>> _pdfItems(AppState app) =>
    _pdfRaw(app).whereType<Map<String, dynamic>>().toList();

String _fmtSize(num bytes) {
  if (bytes < 1024) return '${bytes.round()} B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Reader: upload, open from library, page navigation, zoom, last page saved.
class PdfReaderPage extends StatefulWidget {
  const PdfReaderPage({super.key, required this.app, this.openId});
  final AppState app;
  final String? openId;

  @override
  State<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends State<PdfReaderPage> {
  PdfDocument? _doc;
  Map<String, dynamic>? _meta;
  Uint8List? _image;
  int _page = 1;
  double _scale = 1.2;
  bool _loading = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final id = widget.openId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(id);
      });
    }
  }

  @override
  void dispose() {
    _doc?.close();
    super.dispose();
  }

  void _toast(String key) {
    if (mounted) {
      showToast(context, I18n.t(key));
    }
  }

  Future<void> _upload() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf']),
      ],
    );
    if (file == null) {
      return;
    }
    final int size = await file.length();
    if (size > _maxPdfBytes) {
      _toast('pdf_size_limit');
      return;
    }
    Uint8List? bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      bytes = null;
    }
    if (bytes == null) {
      _toast('pdf_save_failed');
      return;
    }
    final id = uid();
    try {
      await PdfStore.save(id, bytes);
    } catch (_) {
      _toast('pdf_save_failed');
      return;
    }
    _pdfRaw(widget.app).insert(0, {
      'id': id,
      'name': file.name,
      'size': size,
      'created': DateTime.now().millisecondsSinceEpoch,
      'lastPage': 1,
    });
    widget.app.save();
    _toast('pdf_uploaded');
    await _open(id);
  }

  Future<void> _open(String id) async {
    Map<String, dynamic>? meta;
    for (final p in _pdfItems(widget.app)) {
      if (p['id'] == id) {
        meta = p;
        break;
      }
    }
    if (meta == null) {
      _toast('pdf_missing');
      return;
    }
    setState(() {
      _loading = true;
      _image = null;
    });
    final bytes = await PdfStore.read(id);
    if (bytes == null) {
      if (mounted) setState(() => _loading = false);
      _toast('pdf_data_missing');
      return;
    }
    try {
      final doc = await PdfDocument.openData(bytes);
      final old = _doc;
      final last = ((meta['lastPage'] ?? 1) as num).toInt();
      if (!mounted) {
        await doc.close();
        return;
      }
      setState(() {
        _doc = doc;
        _meta = meta;
        _page = (last >= 1 && last <= doc.pagesCount) ? last : 1;
        _scale = 1.2;
      });
      await old?.close();
      await _render();
    } catch (_) {
      _toast('pdf_failed');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _render() async {
    final doc = _doc;
    if (doc == null) return;
    setState(() => _busy = true);
    try {
      final page = await doc.getPage(_page);
      final img = await page.render(
        width: page.width * _scale,
        height: page.height * _scale,
        format: PdfPageImageFormat.jpeg,
      );
      await page.close();
      if (mounted && img != null) {
        setState(() => _image = img.bytes);
      }
      final meta = _meta;
      if (meta != null) {
        meta['lastPage'] = _page;
        widget.app.save();
      }
    } catch (_) {
      _toast('pdf_failed');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _go(int page) {
    final doc = _doc;
    if (doc == null || _busy || page < 1 || page > doc.pagesCount) return;
    _page = page;
    _render();
  }

  void _zoom(double scale) {
    if (_doc == null || _busy) return;
    _scale = scale;
    _render();
  }

  void _openLibrary() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(I18n.t('pdf_library'))),
        body: Padding(padding: const EdgeInsets.all(12), child: PdfLibraryPage(app: widget.app)),
      ),
    )).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    final count = _pdfItems(widget.app).length;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _upload,
                icon: const Icon(Icons.upload_file),
                label: Text(I18n.t('pdf_upload')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _openLibrary,
                icon: const Icon(Icons.library_books_outlined),
                label: Text('${I18n.t('pdf_my_library')} ($count)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading) ...[
          const Center(child: CircularProgressIndicator()),
          Center(child: Text(I18n.t('pdf_loading'))),
        ] else if (doc == null || _image == null)
          Expanded(
            child: Center(
              child: Text(count == 0 ? I18n.t('pdf_no_files') : I18n.t('pdf_pick_from_library')),
            ),
          )
        else ...[
          Expanded(
            child: Container(
              color: Colors.black12,
              child: InteractiveViewer(constrained: false, child: Image.memory(_image!)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(onPressed: _page > 1 ? () => _go(_page - 1) : null, child: Text(I18n.t('pdf_prev'))),
              Text('$_page / ${doc.pagesCount}'),
              TextButton(
                  onPressed: _page < doc.pagesCount ? () => _go(_page + 1) : null,
                  child: Text(I18n.t('pdf_next'))),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(onPressed: () => _zoom(max(0.5, _scale - 0.2)), child: Text(I18n.t('pdf_zoom_out'))),
              TextButton(onPressed: () => _zoom(min(3.0, _scale + 0.2)), child: Text(I18n.t('pdf_zoom_in'))),
              TextButton(onPressed: () => _zoom(1.0), child: Text(I18n.t('pdf_fit'))),
            ],
          ),
        ],
        const SizedBox(height: 8),
        const TipsCard(ar: pdfSectionTipsAr, en: pdfSectionTipsEn),
      ],
    );
  }
}

/// Full-screen reader opened from the library.
class PdfViewerRoute extends StatelessWidget {
  const PdfViewerRoute({super.key, required this.app, required this.openId});
  final AppState app;
  final String openId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(I18n.t('pdf_reader'))),
      body: Padding(padding: const EdgeInsets.all(12), child: PdfReaderPage(app: app, openId: openId)),
    );
  }
}

/// Library: search, total count, open, delete (with confirmation).
class PdfLibraryPage extends StatefulWidget {
  const PdfLibraryPage({super.key, required this.app});
  final AppState app;

  @override
  State<PdfLibraryPage> createState() => _PdfLibraryPageState();
}

class _PdfLibraryPageState extends State<PdfLibraryPage> {
  String _query = '';

  Future<void> _delete(Map<String, dynamic> p) async {
    final ok = await confirmDialog(context, I18n.t('delete'), '${I18n.t('delete')} "${p['name']}"?');
    if (!ok) return;
    try {
      await PdfStore.delete(p['id'].toString());
    } catch (_) {
      // Same as the web: the metadata is removed even if the file is already gone.
    }
    _pdfRaw(widget.app).removeWhere((x) => x is Map && x['id'] == p['id']);
    widget.app.save();
    if (mounted) setState(() {});
  }

  void _open(Map<String, dynamic> p) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PdfViewerRoute(app: widget.app, openId: p['id'].toString()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final all = _pdfItems(widget.app);
    final items = filterList(all, _query, ['name']);
    return ListView(
      children: [
        SearchField(onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(I18n.t('pdf_total_files')),
                Text('${all.length}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty) EmptyState(I18n.t('pdf_no_library')),
        ...items.map((p) {
          final last = ((p['lastPage'] ?? 1) as num).toInt();
          final created = ((p['created'] ?? 0) as num).toInt();
          return Card(
            child: ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text((p['name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${_fmtSize(((p['size'] ?? 0) as num))} • ${fitShortDate(created)}'
                  '${last > 1 ? ' • ${I18n.t('pdf_page')} $last' : ''}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.menu_book_outlined), onPressed: () => _open(p)),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        const TipsCard(ar: pdfSectionTipsAr, en: pdfSectionTipsEn),
      ],
    );
  }
}
