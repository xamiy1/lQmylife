// Points engine, ported from the web app's addXP() and reverseWaterRewardClaims().
// Signed-in users: the Firestore wallet (users/{uid}) with claim docs, inside one transaction.
// Guests: the same rules stored locally in db['rewards'].
import 'dart:math';

import 'app_state.dart';
import 'cloud.dart';
import 'store.dart';
import 'util.dart';

class RewardResult {
  RewardResult({this.duplicate = false, this.limited = false, this.added = 0, this.balance = 0});
  final bool duplicate;
  final bool limited;
  final int added;
  final int balance;
}

const int dailyPointsLimit = 200;

String _dayKey(DateTime d) => todayKey(d);

Map<String, dynamic> _rewardsOf(Map<String, dynamic> db) {
  if (db['rewards'] is! Map) db['rewards'] = <String, dynamic>{};
  final r = db['rewards'] as Map;
  if (r['points'] is! num) r['points'] = 0;
  if (r['ledger'] is! List) r['ledger'] = <dynamic>[];
  if (r['claims'] is! List) r['claims'] = <dynamic>[];
  if (r['daily'] is! Map) r['daily'] = <String, dynamic>{'day': '', 'earned': 0};
  return r.cast<String, dynamic>();
}

int _num(dynamic v) => (v is num ? v : 0).toInt();

DateTime? _parseAt(dynamic v) => DateTime.tryParse((v ?? '').toString());

class Rewards {
  /// Points balance shown in the app (mirrors the wallet after each change).
  static int balance(Map<String, dynamic> db) => max(0, _num(_rewardsOf(db)['points']));

  static Future<AppState> _ready(AppState app) async {
    final s = app.session;
    if (s != null) {
      final fresh = await Cloud.fresh(s);
      app.session = fresh;
      await _storeSession(fresh.toJson());
    }
    return app;
  }

  static Future<void> _storeSession(Map<String, dynamic> j) => Store.writeSession(j);

  /// Adds points (addXP). [claimId] makes the reward idempotent.
  static Future<RewardResult> add(AppState app, int points, String reason, {String? claimId}) async {
    final amount = max(0, points);
    if (amount == 0) return RewardResult();
    final why = reason.length > 100 ? reason.substring(0, 100) : reason;
    final now = DateTime.now();
    final dKey = _dayKey(now);
    final session = app.session;
    if (session != null) {
      await _ready(app);
      final s = app.session!;
      final result = await Cloud.walletTransaction<RewardResult>(s, [if (claimId != null) claimId], (wallet, claims) {
        if (claimId != null && claims[claimId] != null) {
          return TxOutcome(result: RewardResult(duplicate: true, balance: balance(app.db)));
        }
        final earnedToday = wallet['mlDailyPointsDay'] == dKey ? max(0, _num(wallet['mlDailyPointsEarned'])) : 0;
        final allowed = min(amount, max(0, dailyPointsLimit - earnedToday));
        final current = max(0, _num(wallet['mlPoints']));
        if (allowed == 0) return TxOutcome(result: RewardResult(limited: true, balance: current));
        final newBalance = current + allowed;
        final old = wallet['mlPointsLedger'] is List ? List<dynamic>.from(wallet['mlPointsLedger'] as List) : <dynamic>[];
        final ledger = old.length > 199 ? old.sublist(old.length - 199) : old;
        final entryId = claimId ?? 'xp_${now.millisecondsSinceEpoch}_${uid().substring(0, 5)}';
        ledger.add({'id': entryId, 'amount': allowed, 'reason': why, 'at': now.toUtc().toIso8601String(), 'balance': newBalance});
        return TxOutcome(
          result: RewardResult(added: allowed, balance: newBalance),
          walletSet: {
            'mlPoints': newBalance,
            'mlPointsLedger': ledger,
            'mlPointsUpdatedAt': now.millisecondsSinceEpoch,
            'mlDailyPointsDay': dKey,
            'mlDailyPointsEarned': earnedToday + allowed,
          },
          claimSet: claimId == null
              ? const {}
              : {claimId: {'amount': allowed, 'reason': why, 'createdAt': now.toUtc().toIso8601String()}},
        );
      });
      if (!result.duplicate && !result.limited) {
        _rewardsOf(app.db)['points'] = result.balance;
        app.save();
      }
      return result;
    }

    // Guest mode (local storage in the web app).
    final r = _rewardsOf(app.db);
    var daily = Map<String, dynamic>.from(r['daily'] as Map);
    if (daily['day'] != dKey) daily = {'day': dKey, 'earned': 0};
    final allowed = min(amount, max(0, dailyPointsLimit - _num(daily['earned'])));
    if (allowed == 0) return RewardResult(limited: true, balance: balance(app.db));
    final claims = (r['claims'] as List).map((e) => e.toString()).toList();
    if (claimId != null) {
      if (claims.contains(claimId)) return RewardResult(duplicate: true, balance: balance(app.db));
      claims.add(claimId);
      r['claims'] = claims.length > 300 ? claims.sublist(claims.length - 300) : claims;
    }
    final newBalance = balance(app.db) + allowed;
    final ledger = (r['ledger'] as List).toList();
    ledger.add({
      'id': claimId ?? 'xp_${now.millisecondsSinceEpoch}_${uid().substring(0, 5)}',
      'amount': allowed,
      'reason': why,
      'at': now.toUtc().toIso8601String(),
      'balance': newBalance,
    });
    r['ledger'] = ledger.length > 200 ? ledger.sublist(ledger.length - 200) : ledger;
    daily['earned'] = _num(daily['earned']) + allowed;
    r['daily'] = daily;
    r['points'] = newBalance;
    app.save();
    return RewardResult(added: allowed, balance: newBalance);
  }

  /// Reverses rewards by claim id (reverseWaterRewardClaims). Returns the points removed.
  static Future<int> reverse(AppState app, List<String> claimIds) async {
    final ids = claimIds.where((e) => e.isNotEmpty).toSet().toList();
    if (ids.isEmpty) return 0;
    final now = DateTime.now();
    final dKey = _dayKey(now);
    final session = app.session;
    if (session != null) {
      await _ready(app);
      final s = app.session!;
      final amount = await Cloud.walletTransaction<int>(s, ids, (wallet, claims) {
        final ledger = wallet['mlPointsLedger'] is List ? List<dynamic>.from(wallet['mlPointsLedger'] as List) : <dynamic>[];
        bool inIds(dynamic e) => e is Map && ids.contains(e['id'].toString());
        final removed = ledger.where(inIds).cast<Map>().toList();
        final ledgerIds = removed.map((e) => e['id'].toString()).toSet();
        final fallback = [for (final id in ids) if (claims[id] != null && !ledgerIds.contains(id)) MapEntry(id, claims[id]!)];
        final amount = removed.fold<int>(0, (a, e) => a + max(0, _num(e['amount']))) +
            fallback.fold<int>(0, (a, e) => a + max(0, _num(e.value['amount'])));
        final removedToday = removed
                .where((e) {
                  final d = _parseAt(e['at']);
                  return d != null && _dayKey(d.toLocal()) == dKey;
                })
                .fold<int>(0, (a, e) => a + max(0, _num(e['amount']))) +
            fallback
                .where((e) {
                  final d = _parseAt(e.value['createdAt']);
                  return d != null && _dayKey(d.toLocal()) == dKey;
                })
                .fold<int>(0, (a, e) => a + max(0, _num(e.value['amount'])));
        final nextLedger = ledger.where((e) => !inIds(e)).toList();
        double firstRemovedAt = double.infinity;
        for (final e in removed) {
          final t = _parseAt(e['at']);
          if (t != null) firstRemovedAt = min(firstRemovedAt, t.millisecondsSinceEpoch.toDouble());
        }
        if (amount > 0 && firstRemovedAt.isFinite) {
          for (final e in nextLedger) {
            if (e is! Map) continue;
            final t = _parseAt(e['at']);
            if (t != null && t.millisecondsSinceEpoch >= firstRemovedAt && e['balance'] is num) {
              e['balance'] = max(0, (e['balance'] as num) - amount);
            }
          }
        }
        final balanceNow = max(0, _num(wallet['mlPoints']) - amount);
        final earned = max(0, _num(wallet['mlDailyPointsEarned']) - (wallet['mlDailyPointsDay'] == dKey ? removedToday : 0));
        return TxOutcome(
          result: amount,
          walletSet: {
            'mlPoints': balanceNow,
            'mlPointsLedger': nextLedger,
            'mlPointsUpdatedAt': now.millisecondsSinceEpoch,
            'mlDailyPointsEarned': earned,
          },
          claimDelete: [for (final id in ids) if (claims[id] != null) id],
        );
      });
      _rewardsOf(app.db)['points'] = max(0, balance(app.db) - amount);
      app.save();
      return amount;
    }

    // Guest mode.
    final r = _rewardsOf(app.db);
    final ledger = (r['ledger'] as List).whereType<Map>().toList();
    final claims = (r['claims'] as List).map((e) => e is Map ? (e['id'] ?? '').toString() : e.toString()).where((e) => e.isNotEmpty).toList();
    final daily = Map<String, dynamic>.from(r['daily'] as Map);
    bool inIds(Map e) => ids.contains(e['id'].toString());
    final removed = ledger.where(inIds).toList();
    final removedIds = removed.map((e) => e['id'].toString()).toSet();
    final legacyClaims = ids.where((id) => claims.contains(id) && !removedIds.contains(id)).toList();
    final legacyAmount = legacyClaims.fold<int>(
        0, (a, id) => a + (id.contains('_extra_') ? 10 : (id.endsWith('_normal') ? 20 : 50)));
    final amount = removed.fold<int>(0, (a, e) => a + max(0, _num(e['amount']))) + legacyAmount;
    final removedToday = removed.where((e) {
          final d = _parseAt(e['at']);
          return d != null && _dayKey(d.toLocal()) == dKey;
        }).fold<int>(0, (a, e) => a + max(0, _num(e['amount']))) +
        legacyAmount;
    final nextLedger = ledger.where((e) => !inIds(e)).toList();
    double firstRemovedAt = double.infinity;
    for (final e in removed) {
      final t = _parseAt(e['at']);
      if (t != null) firstRemovedAt = min(firstRemovedAt, t.millisecondsSinceEpoch.toDouble());
    }
    if (amount > 0 && firstRemovedAt.isFinite) {
      for (final e in nextLedger) {
        final t = _parseAt(e['at']);
        if (t != null && t.millisecondsSinceEpoch >= firstRemovedAt && e['balance'] is num) {
          e['balance'] = max(0, (e['balance'] as num) - amount);
        }
      }
    }
    final nextClaims = claims.where((id) => !ids.contains(id)).toList();
    r['claims'] = nextClaims.length > 300 ? nextClaims.sublist(nextClaims.length - 300) : nextClaims;
    if (daily['day'] == dKey) daily['earned'] = max(0, _num(daily['earned']) - removedToday);
    r['daily'] = daily;
    r['ledger'] = nextLedger;
    r['points'] = max(0, balance(app.db) - amount);
    app.save();
    return amount;
  }
}
