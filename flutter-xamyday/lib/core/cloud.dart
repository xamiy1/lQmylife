import 'dart:convert';
import 'dart:io';

import 'native_auth.dart';

// Supabase project of the Dart app. The publishable key is a public client key
// (it ships in every app build); data access is limited by row-level security
// on the mylife_* tables. The web app stays on its own backend.
const String supabaseUrl = 'https://xpjrqwyqmgphjrgbtaro.supabase.co';
const String supabaseAnonKey = 'sb_publishable_aSO59cDEM1Ln_SjhItRkdQ_QyTaDXiO';

/// Deep link the browser returns to after Google sign-in (allowed in Supabase auth settings).
const String googleRedirect = 'xamyday://auth-callback';

/// Uses the Supabase REST (PostgREST) and Auth (GoTrue) APIs directly with dart:io,
/// so no Supabase plugin is required.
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

/// Result of a wallet transaction: the value to return and the writes to commit.
class TxOutcome<T> {
  TxOutcome({required this.result, this.walletSet, this.claimSet = const {}, this.claimDelete = const []});
  final T result;
  final Map<String, dynamic>? walletSet;
  final Map<String, Map<String, dynamic>> claimSet;
  final List<String> claimDelete;
}

class Cloud {
  static final Uri _base = Uri.parse(supabaseUrl);

  static Uri _auth(String path, [Map<String, String>? query]) => Uri.https(_base.host, '/auth/v1/$path', query);
  static Uri _rest(String table, [Map<String, String>? query]) => Uri.https(_base.host, '/rest/v1/$table', query);
  static Uri _rpc(String name) => Uri.https(_base.host, '/rest/v1/rpc/$name');

  // ---------- HTTP helper ----------

  /// Sends one JSON request and returns the decoded body (null when empty).
  /// Errors become CloudException with a short code (see [_errorCode]) or 'NETWORK'.
  static Future<dynamic> _send(String method, Uri uri,
      {Object? body, String? bearer, Map<String, String>? headers}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.openUrl(method, uri);
      req.headers.contentType = ContentType.json;
      req.headers.set('apikey', supabaseAnonKey);
      if (bearer != null) req.headers.set('Authorization', 'Bearer $bearer');
      headers?.forEach(req.headers.set);
      if (body != null) req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      dynamic decoded;
      try {
        decoded = text.isEmpty ? null : jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
      if (res.statusCode >= 400) throw CloudException(_errorCode(decoded, res.statusCode));
      return decoded;
    } on CloudException {
      rethrow;
    } catch (_) {
      // Socket, TLS, timeout or encoding errors all mean "no usable connection".
      throw CloudException('NETWORK');
    } finally {
      client.close(force: true);
    }
  }

  /// Maps Supabase error bodies (GoTrue and PostgREST) to the codes the app understands.
  static String _errorCode(dynamic body, int status) {
    final map = body is Map ? body : const <String, dynamic>{};
    final code = (map['error_code'] ?? '').toString();
    final text = (map['msg'] ?? map['message'] ?? map['error_description'] ?? map['error'] ?? '').toString();
    final lower = text.toLowerCase();
    if (code == 'invalid_credentials' || text.contains('Invalid login credentials')) return 'INVALID_LOGIN_CREDENTIALS';
    if (code == 'user_already_exists' || code == 'email_exists') return 'EMAIL_EXISTS';
    if (code == 'weak_password') return 'WEAK_PASSWORD';
    if (code == 'email_address_invalid' || (code == 'validation_failed' && lower.contains('email'))) return 'INVALID_EMAIL';
    if (code == 'email_not_confirmed') return 'EMAIL_NOT_CONFIRMED';
    if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' || status == 429) return 'RATE_LIMITED';
    if (text.contains('CONFLICT')) return 'CONFLICT';
    if (status == 401 || text.contains('NOT_SIGNED_IN') || text.contains('JWT')) return 'SESSION_EXPIRED';
    return text.isEmpty ? 'HTTP $status' : text;
  }

  // ---------- Auth ----------

  static CloudSession _sessionFrom(Map<String, dynamic> j, String fallbackEmail) {
    final user = j['user'] is Map ? j['user'] as Map : const <String, dynamic>{};
    return CloudSession(
      uid: (user['id'] ?? '').toString(),
      email: (user['email'] ?? fallbackEmail).toString(),
      idToken: (j['access_token'] ?? '').toString(),
      refreshToken: (j['refresh_token'] ?? '').toString(),
      expiresAt: DateTime.now().add(Duration(seconds: int.tryParse('${j['expires_in'] ?? 3600}') ?? 3600)),
    );
  }

  static Future<CloudSession> signIn(String email, String password) async {
    final json = await _send('POST', _auth('token', {'grant_type': 'password'}), body: {'email': email, 'password': password});
    return _sessionFrom(json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{}, email);
  }

  static Future<CloudSession> signUp(String email, String password) async {
    final json = await _send('POST', _auth('signup'), body: {'email': email, 'password': password});
    final map = json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    // Without auto-confirm the API returns no session until the email is confirmed.
    if (map['access_token'] == null) throw CloudException('EMAIL_NOT_CONFIRMED');
    return _sessionFrom(map, email);
  }

  /// Google sign-in: the browser opens Supabase's Google flow, which returns to
  /// xamyday://auth-callback with the tokens in the URL fragment (implicit flow).
  static Future<CloudSession> signInWithGoogle() async {
    final url = _auth('authorize', {'provider': 'google', 'redirect_to': googleRedirect}).toString();
    try {
      await NativeAuth.openUrl(url);
    } catch (_) {
      throw CloudException('GOOGLE_UNAVAILABLE');
    }
    final deadline = DateTime.now().add(const Duration(minutes: 3));
    while (DateTime.now().isBefore(deadline)) {
      String? link;
      try {
        link = await NativeAuth.takeLink();
      } catch (_) {
        throw CloudException('GOOGLE_UNAVAILABLE');
      }
      if (link != null && link.startsWith('$googleRedirect')) return _sessionFromCallback(link);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    throw CloudException('GOOGLE_TIMEOUT');
  }

  static Future<CloudSession> _sessionFromCallback(String link) async {
    final uri = Uri.parse(link);
    final params = Uri.splitQueryString(uri.fragment.isNotEmpty ? uri.fragment : uri.query);
    if (params['error'] != null || params['error_description'] != null) {
      throw CloudException(params['error'] == 'access_denied' ? 'GOOGLE_CANCELLED' : 'GOOGLE_FAILED');
    }
    final access = params['access_token'];
    final refresh = params['refresh_token'];
    if (access == null || refresh == null || access.isEmpty || refresh.isEmpty) throw CloudException('GOOGLE_FAILED');
    final user = await _send('GET', _auth('user'), bearer: access);
    final map = user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{};
    return CloudSession(
      uid: (map['id'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      idToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.now().add(Duration(seconds: int.tryParse(params['expires_in'] ?? '') ?? 3600)),
    );
  }

  static Future<void> sendPasswordReset(String email) async {
    await _send('POST', _auth('recover'), body: {'email': email});
  }

  /// Returns a session with a fresh access token (refreshes it when near expiry).
  static Future<CloudSession> fresh(CloudSession s) async {
    if (s.expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return s;
    try {
      final json = await _send('POST', _auth('token', {'grant_type': 'refresh_token'}), body: {'refresh_token': s.refreshToken});
      final map = json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
      s.idToken = (map['access_token'] ?? '').toString();
      s.refreshToken = (map['refresh_token'] ?? s.refreshToken).toString();
      s.expiresAt = DateTime.now().add(Duration(seconds: int.tryParse('${map['expires_in'] ?? 3600}') ?? 3600));
      return s;
    } on CloudException catch (e) {
      if (e.message == 'NETWORK') rethrow;
      throw CloudException('SESSION_EXPIRED');
    }
  }

  // ---------- App data: one row per user (mylife_user_data.doc) ----------

  /// Reads the user's data. Returns null when the user has no cloud copy yet.
  static Future<Map<String, dynamic>?> pull(CloudSession s) async {
    final rows = await _send('GET', _rest('mylife_user_data', {'select': 'doc', 'user_id': 'eq.${s.uid}'}), bearer: s.idToken);
    if (rows is! List || rows.isEmpty || rows.first is! Map) return null;
    final doc = (rows.first as Map)['doc'];
    return doc is Map ? Map<String, dynamic>.from(doc) : <String, dynamic>{};
  }

  /// Merges top-level keys into the user's data (same as Firestore set(..., {merge: true})).
  static Future<void> push(CloudSession s, Map<String, dynamic> db) async {
    final patch = <String, dynamic>{};
    db.forEach((k, v) {
      if (v != null) patch[k] = v;
    });
    if (patch.isEmpty) return;
    await _send('POST', _rpc('mylife_merge_user_data'), body: {'p_patch': patch}, bearer: s.idToken);
  }

  // ---------- Wallet transactions (points) ----------

  static Map<String, dynamic> _objectOf(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  /// Runs one wallet change. [compute] sees the current wallet fields (keys starting with
  /// "ml") and the reward claims (null when missing). The write is applied only when those
  /// values are unchanged (database row lock in mylife_apply_wallet_tx); otherwise it retries.
  static Future<T> walletTransaction<T>(
    CloudSession s,
    List<String> claimIds,
    TxOutcome<T> Function(Map<String, dynamic> wallet, Map<String, Map<String, dynamic>?> claims) compute,
  ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await _walletOnce(s, claimIds, compute);
      } on CloudException catch (e) {
        if (e.message != 'CONFLICT') rethrow;
      }
    }
    throw CloudException('CONFLICT');
  }

  static Future<T> _walletOnce<T>(
    CloudSession s,
    List<String> claimIds,
    TxOutcome<T> Function(Map<String, dynamic> wallet, Map<String, Map<String, dynamic>?> claims) compute,
  ) async {
    final rows = await _send('GET', _rest('mylife_user_data', {'select': 'doc', 'user_id': 'eq.${s.uid}'}), bearer: s.idToken);
    final doc = (rows is List && rows.isNotEmpty && rows.first is Map) ? _objectOf((rows.first as Map)['doc']) : <String, dynamic>{};
    final wallet = <String, dynamic>{};
    doc.forEach((k, v) {
      if (k.startsWith('ml')) wallet[k] = v;
    });
    final claims = <String, Map<String, dynamic>?>{};
    for (final id in claimIds) {
      final found = await _send('GET', _rest('mylife_reward_claims', {'select': 'data', 'user_id': 'eq.${s.uid}', 'id': 'eq.$id'}), bearer: s.idToken);
      claims[id] = (found is List && found.isNotEmpty && found.first is Map) ? _objectOf((found.first as Map)['data']) : null;
    }
    final out = compute(wallet, claims);
    await _send('POST', _rpc('mylife_apply_wallet_tx'), bearer: s.idToken, body: {
      'p_read': wallet,
      'p_set': out.walletSet ?? <String, dynamic>{},
      'p_claims_read': {for (final e in claims.entries) e.key: e.value != null},
      'p_claims_set': out.claimSet,
      'p_claims_delete': out.claimDelete,
    });
    return out.result;
  }

  // ---------- Linkbook: mylife_contact_vault (one row per contact) ----------

  /// Lists every contact of the signed-in user (pages of 1000 rows).
  static Future<List<Map<String, dynamic>>> listContacts(CloudSession s) async {
    final out = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final rows = await _send('GET', _rest('mylife_contact_vault', {
        'select': 'id,data',
        'user_id': 'eq.${s.uid}',
        'order': 'id.asc',
        'limit': '1000',
        'offset': '$offset',
      }), bearer: s.idToken);
      if (rows is! List || rows.isEmpty) break;
      for (final r in rows) {
        if (r is! Map) continue;
        final data = _objectOf(r['data']);
        data['id'] = r['id'].toString();
        out.add(data);
      }
      if (rows.length < 1000) break;
      offset += rows.length;
    }
    return out;
  }

  /// Creates or replaces one contact (the full record is written).
  static Future<void> saveContact(CloudSession s, String id, Map<String, dynamic> data) async {
    final clean = <String, dynamic>{};
    data.forEach((k, v) {
      if (k != 'id' && v != null) clean[k] = v;
    });
    await _send('POST', _rest('mylife_contact_vault', {'on_conflict': 'user_id,id'}),
        bearer: s.idToken,
        headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'},
        body: [
          {'user_id': s.uid, 'id': id, 'data': clean}
        ]);
  }

  static Future<void> deleteContact(CloudSession s, String id) async {
    await _send('DELETE', _rest('mylife_contact_vault', {'user_id': 'eq.${s.uid}', 'id': 'eq.$id'}), bearer: s.idToken);
  }
}
