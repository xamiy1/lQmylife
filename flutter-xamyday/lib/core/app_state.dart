import 'dart:async';

import 'package:flutter/foundation.dart';

import 'cloud.dart';
import 'db.dart';
import 'i18n.dart';
import 'notify.dart';
import 'store.dart';
import 'util.dart';

/// Holds the whole app data (same DB shape as the web app), saves it locally
/// on every change and pushes it to the cloud when signed in.
/// Cloud sync (Supabase) is off for now: the app works fully on the device.
/// Set to true when sign-in is linked again; nothing else needs to change.
const bool cloudSyncEnabled = false;

class AppState extends ChangeNotifier {
  Map<String, dynamic> db = defaultDb();
  CloudSession? session;
  bool loaded = false;
  String syncStatus = 'off'; // off | syncing | synced | failed | offline

  Timer? _pushTimer;

  Future<void> load() async {
    final saved = await Store.readDb();
    if (saved != null) db = normalizeDb(saved);
    _syncDateFormat();
    I18n.lang = (db['preferences'] is Map && (db['preferences'] as Map)['language'] is String)
        ? (db['preferences'] as Map)['language'] as String
        : 'ar';
    final sess = cloudSyncEnabled ? await Store.readSession() : null;
    if (sess != null) {
      try {
        session = CloudSession.fromJson(sess);
        syncStatus = 'syncing';
      } catch (_) {
        session = null;
      }
    }
    loaded = true;
    notifyListeners();
    if (session != null) {
      await pullFromCloud();
    }
  }

  /// Saves locally right away and schedules a cloud push.
  void _syncDateFormat() {
    final p = db['preferences'];
    dateFormatPref = (p is Map && p['dateFormat'] is String) ? p['dateFormat'] as String : 'auto';
  }

  void save() {
    _syncDateFormat();
    Store.writeDb(db);
    Reminders.scheduleSoon(db);
    if (session != null) {
      _pushTimer?.cancel();
      _pushTimer = Timer(const Duration(milliseconds: 1200), pushToCloud);
    }
    notifyListeners();
  }

  void setLanguage(String lang) {
    I18n.lang = lang;
    (db['preferences'] as Map)['language'] = lang;
    save();
  }

  void setDark(bool dark) => setThemeMode(dark ? 'dark' : 'light');

  /// 'system', 'light' or 'dark'.
  void setThemeMode(String mode) {
    db['themeMode'] = mode;
    save();
  }

  Future<String?> signIn(String email, String password, {bool create = false}) async {
    try {
      final s = create
          ? await Cloud.signUp(email, password)
          : await Cloud.signIn(email, password);
      return await _finishSignIn(s);
    } on CloudException catch (e) {
      return _friendly(e.message);
    }
  }

  /// Google sign-in through the browser (Supabase OAuth).
  Future<String?> signInWithGoogle() async {
    try {
      return await _finishSignIn(await Cloud.signInWithGoogle());
    } on CloudException catch (e) {
      if (e.message == 'GOOGLE_CANCELLED') return null;
      return _friendly(e.message);
    }
  }

  Future<String?> _finishSignIn(CloudSession s) async {
    session = s;
    db['auth'] = {'username': (db['auth'] as Map)['username'] ?? '', 'isLoggedIn': true, 'email': s.email, 'uid': s.uid};
    await Store.writeSession(s.toJson());
    await pullFromCloud();
    notifyListeners();
    return null;
  }

  /// Keeps local data and the cloud copy identical after sign-in.
  /// The cloud copy wins when it exists (same as the web restore).
  Future<void> pullFromCloud() async {
    final s = session;
    if (s == null) return;
    syncStatus = 'syncing';
    notifyListeners();
    try {
      final fresh = await Cloud.fresh(s);
      session = fresh;
      await Store.writeSession(fresh.toJson());
      final remote = await Cloud.pull(fresh);
      if (remote != null && remote.isNotEmpty) {
        final merged = normalizeDb(remote);
        // Keep the local sign-in info and the chosen language.
        merged['auth'] = db['auth'];
        db = merged;
        I18n.lang = ((db['preferences'] as Map?)?['language'] ?? 'ar').toString();
        await Store.writeDb(db);
      } else {
        await Cloud.push(fresh, db);
      }
      syncStatus = 'synced';
    } on CloudException catch (e) {
      syncStatus = e.message == 'NETWORK' ? 'offline' : 'failed';
      if (e.message == 'SESSION_EXPIRED') await signOut(keepLocal: true);
    }
    notifyListeners();
  }

  Future<void> pushToCloud() async {
    final s = session;
    if (s == null) return;
    syncStatus = 'syncing';
    notifyListeners();
    try {
      final fresh = await Cloud.fresh(s);
      session = fresh;
      await Store.writeSession(fresh.toJson());
      await Cloud.push(fresh, db);
      syncStatus = 'synced';
    } on CloudException catch (e) {
      syncStatus = e.message == 'NETWORK' ? 'offline' : 'failed';
    }
    notifyListeners();
  }

  Future<void> signOut({bool keepLocal = true}) async {
    _pushTimer?.cancel();
    session = null;
    syncStatus = 'off';
    db['auth'] = {'username': '', 'isLoggedIn': false, 'email': '', 'uid': ''};
    await Store.writeSession(null);
    if (!keepLocal) {
      db = defaultDb();
    }
    await Store.writeDb(db);
    notifyListeners();
  }

  void resetData() {
    db['tasks'] = <dynamic>[];
    db['habits'] = <dynamic>[];
    db['notes'] = <dynamic>[];
    db['goals'] = <dynamic>[];
    save();
  }

  String _friendly(String code) {
    if (code == 'NETWORK') return I18n.t('network_error');
    if (code.contains('EMAIL_EXISTS')) return I18n.ar ? 'البريد مستخدم بالفعل' : 'Email already in use';
    if (code.contains('EMAIL_NOT_FOUND') || code.contains('INVALID_PASSWORD') || code.contains('INVALID_LOGIN_CREDENTIALS')) {
      return I18n.ar ? 'البريد أو كلمة المرور غير صحيحة' : 'Wrong email or password';
    }
    if (code.contains('WEAK_PASSWORD')) return I18n.t('validation_password');
    if (code == 'EMAIL_NOT_CONFIRMED') {
      return I18n.ar ? 'تم إنشاء الحساب، أكّد بريدك الإلكتروني ثم سجّل الدخول' : 'Account created. Confirm your email, then sign in';
    }
    if (code == 'RATE_LIMITED') {
      return I18n.ar ? 'محاولات كثيرة، حاول بعد قليل' : 'Too many attempts. Try again shortly';
    }
    if (code == 'GOOGLE_TIMEOUT' || code == 'GOOGLE_FAILED' || code == 'GOOGLE_UNAVAILABLE') {
      return I18n.ar ? 'تعذر تسجيل الدخول بـ Google' : 'Google sign-in failed';
    }
    if (code.contains('INVALID_EMAIL')) return I18n.t('validation_email');
    return code;
  }
}
