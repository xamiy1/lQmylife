// vCard import and export for the Linkbook, ported from the web's parseVcf() and exportVcf()
// (life-app/index.html, Linkbook section around line 4300).

/// Web norm(): keeps digits and a leading '+'. Used for duplicate detection.
String normPhone(String s) {
  final kept = s.replaceAll(RegExp(r'[^\d+]'), '');
  return kept.replaceAllMapped(RegExp(r'(?!^)\+'), (_) => '');
}

/// Web clean() for one contact row.
Map<String, String> cleanContact(Map<String, dynamic> x) => {
      'name': (x['name'] ?? '').toString().trim(),
      'phone': (x['phone'] ?? '').toString().trim(),
      'email': (x['email'] ?? '').toString().trim(),
      'company': (x['company'] ?? '').toString().trim(),
      'notes': (x['notes'] ?? '').toString().trim(),
    };

String _unescape(String s) => s
    .replaceAll(RegExp(r'\\n', caseSensitive: false), ' ')
    .replaceAll('\\,', ',')
    .replaceAll('\\;', ';')
    .replaceAll('\\\\', '\\')
    .trim();

/// Web parseVcf(): reads every BEGIN:VCARD block. Keeps contacts with a name and a phone or email.
List<Map<String, String>> parseVcf(String text) {
  final unfolded = text.replaceAll(RegExp(r'\r\n[ \t]'), '').replaceAll(RegExp(r'\n[ \t]'), '');
  final blocks = unfolded.split(RegExp(r'BEGIN:VCARD', caseSensitive: false)).skip(1);
  final out = <Map<String, String>>[];
  for (final b in blocks) {
    final c = <String, String>{'name': '', 'phone': '', 'email': '', 'company': '', 'notes': ''};
    for (final line in b.split(RegExp(r'\r?\n'))) {
      final i = line.indexOf(':');
      if (i < 0) continue;
      final key = line.substring(0, i).split(';').first.toUpperCase();
      final v = _unescape(line.substring(i + 1));
      if (key == 'FN') {
        if (c['name']!.isEmpty) c['name'] = v;
      } else if (key == 'N') {
        if (c['name']!.isEmpty) c['name'] = v.replaceAll(';', ' ');
      } else if (key == 'TEL') {
        if (c['phone']!.isEmpty) c['phone'] = v;
      } else if (key == 'EMAIL') {
        if (c['email']!.isEmpty) c['email'] = v;
      } else if (key == 'ORG') {
        if (c['company']!.isEmpty) c['company'] = v.replaceAll(';', ' ');
      } else if (key == 'NOTE') {
        if (c['notes']!.isEmpty) c['notes'] = v;
      }
    }
    if (c['name']!.isNotEmpty && (c['phone']!.isNotEmpty || c['email']!.isNotEmpty)) out.add(c);
  }
  return out;
}

String _escape(String s) =>
    s.replaceAll('\\', '\\\\').replaceAll('\n', '\\n').replaceAll(',', '\\,').replaceAll(';', '\\;');

/// Web exportVcf(): one VCARD per contact, CRLF line endings, trailing CRLF.
String buildVcf(List<Map<String, dynamic>> rows) {
  final cards = rows.map((c) {
    String v(String k) => _escape((c[k] ?? '').toString());
    final lines = [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'FN:${v('name')}',
      if ((c['phone'] ?? '').toString().isNotEmpty) 'TEL;TYPE=CELL:${v('phone')}',
      if ((c['email'] ?? '').toString().isNotEmpty) 'EMAIL:${v('email')}',
      if ((c['company'] ?? '').toString().isNotEmpty) 'ORG:${v('company')}',
      if ((c['notes'] ?? '').toString().isNotEmpty) 'NOTE:${v('notes')}',
      'END:VCARD',
    ];
    return lines.join('\r\n');
  }).toList();
  return '${cards.join('\r\n')}\r\n';
}
