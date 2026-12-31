// App usage time, ported from the web's foreground tracking (localStorage 'mylife_usage_daily_v1').
// Seconds are counted while the app is resumed and attributed to the local day they occur on.
// Stored in db['usageDaily'] as { 'YYYY-MM-DD': seconds }. Saved locally only, so it does not
// trigger a cloud push on every tick; it reaches the cloud with the next normal save.
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_state.dart';
import 'store.dart';
import 'util.dart';

class UsageTracker with WidgetsBindingObserver {
  UsageTracker(this.app);

  final AppState app;
  Timer? _timer;
  DateTime? _mark;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  void stop() {
    _pause();
    WidgetsBinding.instance.removeObserver(this);
  }

  void _resume() {
    if (_mark != null) return;
    _mark = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _flush());
  }

  void _pause() {
    _flush();
    _timer?.cancel();
    _timer = null;
    _mark = null;
  }

  void _flush() {
    final mark = _mark;
    if (mark == null) return;
    final now = DateTime.now();
    var cursor = mark;
    while (true) {
      final nextMidnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
      final end = now.isBefore(nextMidnight) ? now : nextMidnight;
      final secs = end.difference(cursor).inSeconds;
      if (secs > 0) _add(todayKey(cursor), secs);
      if (end == now) break;
      cursor = nextMidnight;
    }
    _mark = now;
    Store.writeDb(app.db);
  }

  void _add(String key, int secs) {
    if (app.db['usageDaily'] is! Map) app.db['usageDaily'] = <String, dynamic>{};
    final m = app.db['usageDaily'] as Map;
    m[key] = (((m[key] ?? 0) as num).toInt()) + secs;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      _pause();
    }
  }
}
