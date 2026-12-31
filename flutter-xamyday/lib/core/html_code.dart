// HTML playground helpers, ported from the web's runPreview, exportProject, importProject and the project list.

const int htmlMaxProjects = 50;

class HtmlCode {
  HtmlCode({this.html = '', this.css = '', this.js = ''});
  String html;
  String css;
  String js;

  Map<String, dynamic> toMap() => {'html': html, 'css': css, 'js': js};

  factory HtmlCode.fromMap(Object? m) {
    if (m is! Map) return HtmlCode();
    return HtmlCode(
      html: (m['html'] ?? '').toString(),
      css: (m['css'] ?? '').toString(),
      js: (m['js'] ?? '').toString(),
    );
  }
}

/// Makes sure db['html'] has the web shape: projects, currentCode and currentName.
Map<String, dynamic> htmlState(Map<String, dynamic> db) {
  if (db['html'] is! Map) db['html'] = <String, dynamic>{};
  final h = db['html'] as Map<String, dynamic>;
  if (h['projects'] is! List) h['projects'] = <dynamic>[];
  if (h['currentCode'] is! Map) h['currentCode'] = <String, dynamic>{'html': '', 'css': '', 'js': ''};
  if (h['currentName'] is! String) h['currentName'] = 'Project';
  return h;
}

HtmlCode currentCode(Map<String, dynamic> db) => HtmlCode.fromMap(htmlState(db)['currentCode']);

List<Map<String, dynamic>> htmlProjects(Map<String, dynamic> db) =>
    (htmlState(db)['projects'] as List).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

/// Web runPreview(): the code runs inside the preview; an error is shown in the page.
String buildPreviewDocument(HtmlCode c, {required String lang, required String dir}) {
  return '<!DOCTYPE html><html lang="$lang" dir="$dir"><head><meta charset="UTF-8"><style>${c.css}</style></head>'
      '<body>${c.html}<script>try{${c.js}}catch(e){document.body.insertAdjacentHTML(\'beforeend\','
      '\'<div style="color:red;padding:10px;background:#fee">Error: \'+e.message+\'</div>\')}<\\/script></body></html>';
}

String _escapeHtml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Web exportProject(): one standalone .html file. The file name has no characters illegal on disks.
String buildExportDocument(HtmlCode c, String name, {required String lang, required String dir}) {
  final safeName = _escapeHtml(name);
  final safeJs = c.js.replaceAll(RegExp(r'</script', caseSensitive: false), r'<\/script');
  return '<!DOCTYPE html>\n<html lang="$lang" dir="$dir">\n<head>\n<meta charset="UTF-8">\n'
      '<meta name="viewport" content="width=device-width, initial-scale=1">\n<title>$safeName</title>\n'
      '<style>\n${c.css}\n</style>\n</head>\n<body>\n${c.html}\n<script>\n$safeJs\n<\\/script>\n</body>\n</html>';
}

String exportFileName(String name) {
  final cleaned = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '-');
  return (cleaned.isEmpty ? 'MyLife-Project' : cleaned);
}

/// Web importProject(): splits an .html file into html, css and js. Returns the new current code and name.
({HtmlCode code, String name}) parseImportedHtml(String content, String fileName) {
  var html = content;
  final cssParts = <String>[];
  final styleMatches = RegExp(r'<style[^>]*>([\s\S]*?)<\/style>', caseSensitive: false).allMatches(content).toList();
  if (styleMatches.isNotEmpty) {
    for (final m in styleMatches) {
      cssParts.add(m.group(1)!);
    }
    for (final m in styleMatches) {
      html = html.replaceFirst(m.group(0)!, '');
    }
  }
  final jsParts = <String>[];
  final scriptMatches =
      RegExp(r'<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>', caseSensitive: false).allMatches(html).toList();
  if (scriptMatches.isNotEmpty) {
    for (final m in scriptMatches) {
      jsParts.add(m.group(1)!);
    }
    for (final m in scriptMatches) {
      html = html.replaceFirst(m.group(0)!, '');
    }
  }
  final body = RegExp(r'<body[^>]*>([\s\S]*?)<\/body>', caseSensitive: false).firstMatch(html);
  if (body != null) html = body.group(1)!;
  html = html
      .replaceFirst(RegExp(r'<head[^>]*>[\s\S]*?<\/head>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<![^>]*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<\/?html[^>]*>', caseSensitive: false), '');
  final name = fileName.replaceFirst(RegExp(r'\.html?$', caseSensitive: false), '');
  return (
    code: HtmlCode(html: html.trim(), css: cssParts.join('\n').trim(), js: jsParts.join('\n').trim()),
    name: name.isEmpty ? 'Imported' : name,
  );
}
