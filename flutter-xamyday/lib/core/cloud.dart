import 'dart:convert';
import 'dart:io';

// Firebase project of the web app (public web config, not a secret).
// Auth and Firestore are called through their REST APIs with dart:io, so no
// Firebase plugin is required.
const String firebaseApiKey = 'AIzaSyAnGbYrnoUE12KBoDy9uOb2y4w3Su0Bb9w';
const String firebaseProjectId = 'mylife-adc9f';

class CloudException implements Exception {
  CloudException(this.message);
  final String message;
  @override
  String toString() => message;
}

class CloudSession {
  CloudSession({required this.uid, required this.email, required this.idToken, required this.refreshToken, required this.expiresAt});
  final String uid;
  final String email;
  String idToken;
  String refreshToken;
  DateTime expiresAt;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'email': email,
        'idToken': idToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
      };

  static CloudSession fromJson(Map<String, dynamic> j) => CloudSession(
        uid: j['uid'] as String,
        email: (j['email'] ?? '') as String,
        idToken: j['idToken'] as String,
        refreshToken: j['refreshToken'] as String,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(j['expiresAt'] as int),
      );
}

class Cloud {
  // ---------- HTTP helper ----------

  static Future<Map<String, dynamic>> _request(String method, Uri uri,
      {Map<String, dynamic>? body, String? bearer}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.openUrl(method, uri);
      req.headers.contentType = ContentType.json;
      if (bearer != null) req.headers.set('Authorization', 'Bearer $bearer');
      if (body != null) req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
      final map = decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
      if (res.statusCode >= 400) {
        final err = map['error'];
        final msg = err is Map ? (err['message'] ?? 'HTTP ${res.statusCode}') : 'HTTP ${res.statusCode}';
        throw CloudException(msg.toString());
      }
      return map;
    } on CloudException {
      rethrow;
    } catch (_) {
      // Socket, TLS, timeout or format errors all mean "no usable connection".
      throw CloudException('NETWORK');
    } finally {
      client.close(force: true);
    }
  }

  // ---------- Auth ----------

  static Future<CloudSession> signIn(String email, String password) =>
      _authCall('accounts:signInWithPassword', email, password);

  static Future<CloudSession> signUp(String email, String password) =>
      _authCall('accounts:signUp', email, password);

  static Future<CloudSession> _authCall(String endpoint, String email, String password) async {
    final uri = Uri.parse('https://identitytoolkit.googleapis.com/v1/$endpoint?key=$firebaseApiKey');
    final json = await _request('POST', uri, body: {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });
    return CloudSession(
      uid: json['localId'] as String,
      email: (json['email'] ?? email) as String,
      idToken: json['idToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresAt: DateTime.now().add(Duration(seconds: int.parse('${json['expiresIn'] ?? 3600}'))),
    );
  }

  static Future<void> sendPasswordReset(String email) async {
    final uri = Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=$firebaseApiKey');
    await _request('POST', uri, body: {'requestType': 'PASSWORD_RESET', 'email': email});
  }

  /// Returns a session with a fresh id token (refreshes it when near expiry).
  static Future<CloudSession> fresh(CloudSession s) async {
    if (s.expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return s;
    final uri = Uri.parse('https://securetoken.googleapis.com/v1/token?key=$firebaseApiKey');
    final client = HttpClient();
    try {
      final req = await client.postUrl(uri);
      req.headers.contentType = ContentType('application', 'x-www-form-urlencoded');
      req.write('grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(s.refreshToken)}');
      final res = await req.close();
      final map = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
      if (res.statusCode >= 400) throw CloudException('SESSION_EXPIRED');
      s.idToken = map['id_token'] as String;
      s.refreshToken = map['refresh_token'] as String;
      s.expiresAt = DateTime.now().add(Duration(seconds: int.parse('${map['expires_in'] ?? 3600}')));
      return s;
    } on CloudException {
      rethrow;
    } catch (_) {
      throw CloudException('NETWORK');
    } finally {
      client.close(force: true);
    }
  }

  // ---------- Firestore (users/{uid}) ----------

  static Uri _docUri(String uid, [List<String>? fieldPaths]) {
    final base = 'https://firestore.googleapis.com/v1/projects/$firebaseProjectId/databases/(default)/documents/users/$uid';
    if (fieldPaths == null || fieldPaths.isEmpty) return Uri.parse(base);
    final mask = fieldPaths.map((f) => 'updateMask.fieldPaths=${Uri.encodeQueryComponent(f)}').join('&');
    return Uri.parse('$base?$mask');
  }

  /// Reads the user's document. Returns null when it does not exist yet.
  static Future<Map<String, dynamic>?> pull(CloudSession s) async {
    try {
      final json = await _request('GET', _docUri(s.uid), bearer: s.idToken);
      final fields = json['fields'];
      if (fields is! Map) return <String, dynamic>{};
      return fields.map((k, v) => MapEntry(k.toString(), _fromValue(v)));
    } on CloudException catch (e) {
      if (e.message.contains('not found') || e.message.startsWith('HTTP 404')) return null;
      rethrow;
    }
  }

  /// Writes top-level keys only (same as Firestore set(..., {merge: true})).
  static Future<void> push(CloudSession s, Map<String, dynamic> db) async {
    final keys = db.keys.where((k) => db[k] != null).toList();
    if (keys.isEmpty) return;
    final fields = <String, dynamic>{};
    for (final k in keys) {
      fields[k] = _toValue(db[k]);
    }
    await _request('PATCH', _docUri(s.uid, keys), body: {'fields': fields}, bearer: s.idToken);
  }

  // ---------- Linkbook: users/{uid}/contactVault/{id} ----------

  static String _vaultBase(String uid) =>
      'https://firestore.googleapis.com/v1/projects/$firebaseProjectId/databases/(default)/documents/users/$uid/contactVault';

  /// Lists every contact of the signed-in user (follows Firestore page tokens).
  static Future<List<Map<String, dynamic>>> listContacts(CloudSession s) async {
    final out = <Map<String, dynamic>>[];
    String? token;
    do {
      final query = token == null ? '?pageSize=300' : '?pageSize=300&pageToken=${Uri.encodeQueryComponent(token)}';
      final json = await _request('GET', Uri.parse('${_vaultBase(s.uid)}$query'), bearer: s.idToken);
      final docs = json['documents'];
      if (docs is List) {
        for (final d in docs) {
          if (d is! Map) continue;
          final id = (d['name'] ?? '').toString().split('/').last;
          final fields = d['fields'];
          final data = fields is Map
              ? fields.map((k, v) => MapEntry(k.toString(), _fromValue(v)))
              : <String, dynamic>{};
          data['id'] = id;
          out.add(Map<String, dynamic>.from(data));
        }
      }
      final next = json['nextPageToken'];
      token = (next is String && next.isNotEmpty) ? next : null;
    } while (token != null);
    return out;
  }

  /// Creates or replaces one contact document (the full record is written).
  static Future<void> saveContact(CloudSession s, String id, Map<String, dynamic> data) async {
    final fields = <String, dynamic>{};
    data.forEach((k, v) {
      if (k != 'id' && v != null) fields[k] = _toValue(v);
    });
    await _request('PATCH', Uri.parse('${_vaultBase(s.uid)}/$id'), body: {'fields': fields}, bearer: s.idToken);
  }

  static Future<void> deleteContact(CloudSession s, String id) async {
    await _request('DELETE', Uri.parse('${_vaultBase(s.uid)}/$id'), bearer: s.idToken);
  }

  // ---------- Firestore value codec ----------

  static Map<String, dynamic> _toValue(dynamic v) {
    if (v == null) return {'nullValue': null};
    if (v is bool) return {'booleanValue': v};
    if (v is int) return {'integerValue': v.toString()};
    if (v is double) {
      if (v == v.truncateToDouble() && v.abs() < 9e15) return {'integerValue': v.toInt().toString()};
      return {'doubleValue': v};
    }
    if (v is String) return {'stringValue': v};
    if (v is List) return {'arrayValue': {'values': v.map(_toValue).toList()}};
    if (v is Map) {
      return {'mapValue': {'fields': v.map((k, val) => MapEntry(k.toString(), _toValue(val)))}};
    }
    return {'stringValue': v.toString()};
  }

  static dynamic _fromValue(dynamic raw) {
    if (raw is! Map) return null;
    if (raw.containsKey('nullValue')) return null;
    if (raw.containsKey('booleanValue')) return raw['booleanValue'] == true;
    if (raw.containsKey('integerValue')) return int.parse('${raw['integerValue']}');
    if (raw.containsKey('doubleValue')) return (raw['doubleValue'] as num).toDouble();
    if (raw.containsKey('stringValue')) return raw['stringValue'];
    if (raw.containsKey('timestampValue')) return raw['timestampValue'];
    if (raw.containsKey('arrayValue')) {
      final values = (raw['arrayValue'] as Map)['values'];
      if (values is! List) return <dynamic>[];
      return values.map(_fromValue).toList();
    }
    if (raw.containsKey('mapValue')) {
      final fields = (raw['mapValue'] as Map)['fields'];
      if (fields is! Map) return <String, dynamic>{};
      return fields.map((k, v) => MapEntry(k.toString(), _fromValue(v)));
    }
    return null;
  }
}
