import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/life.dart';
import '../core/rewards.dart';
import '../core/util.dart';
import 'common.dart';

/// Same wording style as the web tr(arabic, english).
String tr(String ar, String en) => I18n.ar ? ar : en;

const int _dayMs = 86400000;

/// Health day starts at preferences.healthDayStart (default 06:00), like dayStart().
String healthDayKey(Map<String, dynamic> db, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final start = (((db['preferences'] as Map?)?['healthDayStart']) ?? '06:00').toString().split(':');
  final h = int.tryParse(start.isNotEmpty ? start[0] : '0') ?? 0;
  final m = int.tryParse(start.length > 1 ? start[1] : '0') ?? 0;
  var d = DateTime(n.year, n.month, n.day, h, m);
  if (d.isAfter(n)) d = DateTime(d.year, d.month, d.day - 1, d.hour, d.minute);
  return todayKey(d);
}

String waterUnitText(num ml, String unit) {
  if (unit == 'l') {
    var s = (ml / 1000).toStringAsFixed(2);
    if (s.endsWith('.00')) s = s.substring(0, s.length - 3);
    if (s.endsWith('0') && s.contains('.')) s = s.substring(0, s.length - 1);
    return '$s L';
  }
  return '${ml.round()} ml';
}

Map _waterRecord(Map<String, dynamic> db, String key) {
  db['waterDaily'] ??= <String, dynamic>{};
  final all = db['waterDaily'] as Map;
  if (all[key] is! Map) {
    all[key] = <String, dynamic>{'intakeMl': 0, 'logs': <dynamic>[], 'extraRewardedUnits': 0, 'completionChoice': null};
  }
  final r = all[key] as Map;
  r['intakeMl'] ??= 0;
  r['logs'] ??= <dynamic>[];
  return r;
}

class WaterPage extends StatefulWidget {
  const WaterPage({super.key, required this.app});
  final AppState app;
  @override
  State<WaterPage> createState() => _WaterPageState();
}

class _WaterPageState extends State<WaterPage> {
  final TextEditingController _amount = TextEditingController();
  late String _entryUnit = _prefUnit();
  bool _busy = false;

  String _prefUnit() => ((widget.app.db['preferences'] as Map)['healthWaterUnit'] ?? 'ml').toString();

  Map<String, dynamic> get _db => widget.app.db;

  int get _goal => ((_db['waterGoalMl'] ?? 2000) as num).toInt();
  int get _lockedAt => ((_db['waterGoalLockedAt'] ?? 0) as num).toInt();
  bool get _locked => DateTime.now().millisecondsSinceEpoch - _lockedAt < _dayMs;

  static String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// Web waterRewardExtra(): 10 points per full 500 ml above goal, one claim per unit.
  Future<int> _rewardExtra(String key) async {
    final r = _waterRecord(_db, key);
    final units = max(0, ((r['intakeMl'] as num).toInt()) - _goal) ~/ 500;
    var done = ((r['extraRewardedUnits'] ?? 0) as num).toInt();
    for (var i = done + 1; i <= units; i++) {
      final res = await Rewards.add(widget.app, 10, 'health-water-extra-500ml', claimId: 'health_water_extra_${key}_$i');
      if (res.added > 0 || res.duplicate) {
        done = i;
        r['extraRewardedUnits'] = i;
      } else {
        break;
      }
    }
    return done;
  }

  /// Web askWaterCompletion(): asks once per day when the goal is reached.
  Future<void> _askCompletion(String key) async {
    final r = _waterRecord(_db, key);
    if (((r['intakeMl'] as num).toInt()) < _goal || r['completionChoice'] != null) return;
    final choice = await _chooseCompletion();
    if (choice == null) return;
    r['completionChoice'] = choice;
    r['completedAt'] = DateTime.now().millisecondsSinceEpoch;
    final id = 'health_water_goal_$key';
    if (choice == 'achievement') {
      final list = lifeList(_db);
      if (!list.any((x) => x['sourceId'] == id)) {
        (_db['lifeAchievements'] as List).insert(0, {
          'id': uid(),
          'sourceType': 'health-water',
          'sourceId': id,
          'title': tr('تحقيق هدف الماء اليومي', 'Daily water goal achieved'),
          'completedAt': DateTime.now().millisecondsSinceEpoch,
          'points': 50,
        });
      }
      await Rewards.add(widget.app, 50, 'health-water-achievement', claimId: id);
    } else {
      await Rewards.add(widget.app, 20, 'health-water-normal', claimId: '${id}_normal');
    }
    widget.app.save();
  }

  Future<String?> _chooseCompletion() {
    var choice = 'achievement';
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('اكتمل هدف الماء اليومي', 'Daily water goal completed')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('اختر طريقة تسجيل إكمال الهدف.', 'Choose how to record today’s goal.')),
              const SizedBox(height: 6),
              Text(tr('إنجاز: 50 نقطة', 'Achievement: 50 points')),
              Text(tr('عادي: 20 نقطة', 'Normal: 20 points')),
              const SizedBox(height: 8),
              for (final opt in const ['achievement', 'normal'])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => setD(() => choice = opt),
                  leading: Icon(choice == opt ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                  title: Text(opt == 'achievement'
                      ? tr('تحويل إلى إنجاز', 'Convert to achievement')
                      : tr('إكمال عادي', 'Normal completion')),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(I18n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, choice), child: Text(I18n.t('save'))),
          ],
        ),
      ),
    );
  }

  Future<void> _add() async {
    if (_busy) return;
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) return showToast(context, tr('أدخل كمية صحيحة', 'Enter a valid amount'));
    final ml = (amount * (_entryUnit == 'l' ? 1000 : 1)).round();
    if (ml <= 0 || ml > 10000) {
      return showToast(context, tr('الكمية يجب أن تكون بين 1 و10000 مل', 'Amount must be between 1 and 10000 ml'));
    }
    final key = healthDayKey(_db);
    final r = _waterRecord(_db, key);
    final logs = r['logs'] as List;
    final entry = {'ml': ml, 'at': DateTime.now().millisecondsSinceEpoch};
    setState(() => _busy = true);
    r['intakeMl'] = (r['intakeMl'] as num).toInt() + ml;
    logs.add(entry);
    try {
      await _rewardExtra(key);
      widget.app.save();
      _amount.clear();
      await _askCompletion(key);
    } catch (_) {
      // Roll back the entry so the log and the points stay in step.
      logs.remove(entry);
      r['intakeMl'] = logs.fold<int>(0, (s, e) => s + ((e as Map)['ml'] as num).toInt());
      if (mounted) showToast(context, tr('تعذر تحديث مكافآت الماء. حاول مرة أخرى.', 'Could not update water rewards. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Web delete handler: reverses the claims for units no longer reached and the goal claim
  /// when intake drops below goal. The entry is removed only if the reversal succeeds.
  Future<void> _deleteEntry(String key, int index) async {
    final r = _waterRecord(_db, key);
    final logs = r['logs'] as List;
    if (index < 0 || index >= logs.length || _busy) return;
    final entry = logs[index] as Map;
    final entryMl = ((entry['ml'] ?? 0) as num).toInt();
    final ok = await confirmDialog(
      context,
      tr('حذف تسجيل الماء', 'Delete water entry'),
      tr('هل تريد حذف تسجيل ${waterUnitText(entryMl, _prefUnit())}؟ سيتم خصم النقاط التي مُنحت بسببه إن وُجدت.',
          'Delete this ${waterUnitText(entryMl, _prefUnit())} entry? Any points awarded for it will be deducted.'),
    );
    if (!ok || !mounted) return;
    final goal = _goal;
    final previousUnits = ((r['extraRewardedUnits'] ?? 0) as num).toInt();
    final previousChoice = r['completionChoice'] as String?;
    final nextIntake = max(0, ((r['intakeMl'] as num).toInt()) - entryMl);
    final currentUnits = max(0, nextIntake - goal) ~/ 500;
    final goalId = 'health_water_goal_$key';
    final claims = <String>[
      for (var u = currentUnits + 1; u <= previousUnits; u++) 'health_water_extra_${key}_$u',
      if (nextIntake < goal && previousChoice != null) goalId + (previousChoice == 'normal' ? '_normal' : ''),
    ];
    setState(() => _busy = true);
    try {
      final refunded = await Rewards.reverse(widget.app, claims);
      logs.removeAt(index);
      r['intakeMl'] = logs.fold<int>(0, (s, e) => s + ((e as Map)['ml'] as num).toInt());
      r['extraRewardedUnits'] = min(previousUnits, currentUnits);
      if (((r['intakeMl'] as num).toInt()) < goal && previousChoice != null) {
        _db['lifeAchievements'] = lifeList(_db).where((a) => a['sourceId'] != goalId).toList();
        r['completionChoice'] = null;
        r['completedAt'] = null;
      }
      widget.app.save();
      if (mounted) {
        showToast(context, refunded > 0
            ? tr('تم حذف التسجيل وخصم $refunded نقطة', 'Entry deleted and $refunded points deducted')
            : tr('تم حذف تسجيل الماء', 'Water entry deleted'));
      }
    } catch (_) {
      if (mounted) {
        showToast(context, tr('تعذر حذف التسجيل أو تحديث النقاط. لم يتم حذف التسجيل. حاول مرة أخرى.',
            'Could not update points. The entry was not deleted. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Web healthWaterClearExtra: removes only the amount above goal, newest entries first.
  /// Earned rewards and the goal completion record are left unchanged.
  Future<void> _removeExtra(String key) async {
    final r = _waterRecord(_db, key);
    final goal = _goal;
    final intake = (r['intakeMl'] as num).toInt();
    final excess = max(0, intake - goal);
    if (excess == 0) {
      showToast(context, tr('لا توجد كمية ماء إضافية لحذفها', 'There is no extra water to remove'));
      return;
    }
    final ok = await confirmDialog(
      context,
      tr('حذف الماء الإضافي', 'Remove extra water'),
      '${tr('سيتم حذف كمية الماء التي تتجاوز هدف اليوم فقط، مع الاحتفاظ بكمية الهدف وسجل المكافآت المكتسبة.', 'Only the amount above today’s goal will be removed. Your goal intake and already-earned rewards will remain.')}\n\n${waterUnitText(excess, _prefUnit())}',
    );
    if (!ok || !mounted) return;
    final logs = r['logs'] as List;
    var remove = excess;
    for (var i = logs.length - 1; i >= 0 && remove > 0; i--) {
      final entry = logs[i] as Map;
      final ml = ((entry['ml'] ?? 0) as num).toInt();
      final take = min(max(0, ml), remove);
      entry['ml'] = ml - take;
      remove -= take;
      if ((entry['ml'] as num) <= 0) logs.removeAt(i);
    }
    r['intakeMl'] = min(intake, goal);
    widget.app.save();
    setState(() {});
  }

  Future<void> _editGoal() async {
    if (_locked) return showToast(context, tr('الهدف مقفل لمدة 24 ساعة من آخر حفظ', 'Goal is locked for 24 hours after saving'));
    final unit = _prefUnit();
    final ctrl = TextEditingController(text: unit == 'l' ? (_goal / 1000).toStringAsFixed(2) : '$_goal');
    var newUnit = unit;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('تحديد الهدف اليومي', 'Set daily goal')),
          content: Row(
            children: [
              Expanded(child: TextField(controller: ctrl, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: newUnit,
                items: const [
                  DropdownMenuItem(value: 'ml', child: Text('ml')),
                  DropdownMenuItem(value: 'l', child: Text('L')),
                ],
                onChanged: (v) => setD(() => newUnit = v ?? 'ml'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(I18n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(I18n.t('save'))),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final n = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
    final ml = n == null ? 0 : (n * (newUnit == 'l' ? 1000 : 1)).round();
    if (n == null || ml < 250 || ml > 10000) {
      return showToast(context, tr('اختر قيمة بين 250 و10000 مل', 'Choose 250–10000 ml'));
    }
    _db['waterGoalMl'] = ml;
    _db['waterGoal'] = ml / 250;
    _db['waterGoalLockedAt'] = DateTime.now().millisecondsSinceEpoch;
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final key = healthDayKey(_db);
    final r = _waterRecord(_db, key);
    final intake = (r['intakeMl'] as num).toDouble();
    final unit = _prefUnit();
    final goal = _goal.toDouble();
    final remaining = (goal - intake).clamp(0, double.infinity).toDouble();
    final extra = max(0, intake - goal);
    final pct = (intake / goal * 100).clamp(0, 100).round();
    final unlockAt = DateTime.fromMillisecondsSinceEpoch(_lockedAt + _dayMs);
    final logs = r['logs'] as List;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('الماء', 'Water'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(waterUnitText(intake, unit), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
                Text('${tr('الهدف اليومي', 'Daily goal')}: ${waterUnitText(goal, unit)}'),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: pct / 100),
                const SizedBox(height: 6),
                Text('$pct%'),
                Text('${tr('المتبقي', 'Remaining')}: ${waterUnitText(remaining, unit)}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('إضافة ماء شربته', 'Add water consumed'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(hintText: _entryUnit == 'l' ? '0.25' : '250', border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _entryUnit,
                      items: const [
                        DropdownMenuItem(value: 'ml', child: Text('ml')),
                        DropdownMenuItem(value: 'l', child: Text('L')),
                      ],
                      onChanged: (v) => setState(() => _entryUnit = v ?? 'ml'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton(onPressed: _busy ? null : _add, child: Text(tr('تسجيل الكمية', 'Add amount'))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(tr('الهدف اليومي', 'Daily goal'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    TextButton.icon(
                      onPressed: _locked ? null : _editGoal,
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(tr('تعديل الهدف', 'Edit goal')),
                    ),
                  ],
                ),
                Text(waterUnitText(goal, unit), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(_locked
                    ? '${tr('يمكن تعديل الهدف بعد: ', 'Goal can be changed after: ')}${formatDateTime(unlockAt.millisecondsSinceEpoch)}'
                    : tr('بعد حفظ الهدف يُقفل لمدة 24 ساعة.', 'After saving, the goal is locked for 24 hours.')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('الماء الإضافي بعد الهدف', 'Extra water after goal'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('${waterUnitText(extra, unit)} · ${tr('كل 500 مل تمنح 10 نقاط', 'Every extra 500 ml earns 10 points')}'),
                const SizedBox(height: 4),
                Text('${tr('وحدات المكافأة المحتسبة', 'Rewarded 500 ml units')}: ${r['extraRewardedUnits'] ?? 0}',
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                // Web healthWaterClearExtra: disabled when intake is at or below goal.
                OutlinedButton(
                  onPressed: (intake <= goal || _busy) ? null : () => _removeExtra(key),
                  child: Text(tr('حذف الماء الإضافي لهذا اليوم', 'Remove today’s extra water')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(tr('سجل اليوم', 'Today log'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    Text('${logs.length} ${tr('تسجيلات', 'entries')}', style: const TextStyle(fontSize: 12)),
                  ],
                ),
                if (logs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(tr('لا توجد تسجيلات بعد', 'No entries yet')),
                  ),
                for (var i = logs.length - 1; i >= 0; i--)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(waterUnitText(((logs[i] as Map)['ml'] as num), unit),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_hm(DateTime.fromMillisecondsSinceEpoch(((logs[i] as Map)['at'] as num).toInt()))),
                    trailing: TextButton(
                      onPressed: _busy ? null : () => _deleteEntry(key, i),
                      child: Text('✕ ${tr('حذف', 'Delete')}'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SleepPage extends StatefulWidget {
  const SleepPage({super.key, required this.app});
  final AppState app;
  @override
  State<SleepPage> createState() => _SleepPageState();
}

class _SleepPageState extends State<SleepPage> {
  final TextEditingController _hours = TextEditingController();
  final TextEditingController _target = TextEditingController();

  Map<String, dynamic> get _db => widget.app.db;

  @override
  void initState() {
    super.initState();
    // Web: value=todayH||'' and value=target (default 8).
    final h = _sleepOf(healthDayKey(_db));
    _hours.text = h > 0 ? _numText(h) : '';
    _target.text = _numText(((_db['preferences'] as Map)['sleepGoalHours'] ?? 8) as num);
  }

  static String _numText(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  double _sleepOf(String key) => ((_db['sleep'] as Map?)?[key] as num?)?.toDouble() ?? 0;

  void _save() {
    final v = double.tryParse(_hours.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0.5 || v > 24) {
      return showToast(context, tr('أدخل قيمة بين 0.5 و24 ساعة', 'Enter a value between 0.5 and 24 hours'));
    }
    _db['sleep'] ??= <String, dynamic>{};
    (_db['sleep'] as Map)[healthDayKey(_db)] = v;
    widget.app.save();
    setState(() {});
  }

  void _saveTarget() {
    final v = double.tryParse(_target.text.trim().replaceAll(',', '.'));
    if (v == null || v < 4 || v > 12) {
      return showToast(context, tr('هدف النوم يجب أن يكون بين 4 و12 ساعة', 'Sleep target must be between 4 and 12 hours'));
    }
    (_db['preferences'] as Map)['sleepGoalHours'] = v;
    widget.app.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final todayKeyValue = healthDayKey(_db);
    final todayH = _sleepOf(todayKeyValue);
    final now = DateTime.now();
    final week = <({String label, double hours})>[];
    for (var i = 6; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      week.add((label: _dayName(d), hours: _sleepOf(todayKey(d))));
    }
    final recorded = week.where((x) => x.hours > 0).toList();
    final avg = recorded.isEmpty ? 0.0 : recorded.fold<double>(0, (a, x) => a + x.hours) / recorded.length;
    final targetNow = ((_db['preferences'] as Map)['sleepGoalHours'] ?? 8) as num;
    final maxH = week.fold<double>(10, (m, x) => x.hours > m ? x.hours : m);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('النوم', 'Sleep'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _stat(todayH > 0 ? '${todayH.toStringAsFixed(1)} ${tr('ساعة', 'hrs')}' : '—', tr('نوم اليوم', 'Today'))),
            const SizedBox(width: 10),
            Expanded(child: _stat(avg > 0 ? '${avg.toStringAsFixed(1)} ${tr('ساعة', 'hrs')}' : '—', tr('متوسط 7 أيام مسجلة', '7-day recorded average'))),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('تسجيل ساعات النوم', 'Record sleep duration'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hours,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(hintText: todayH > 0 ? '$todayH' : tr('عدد الساعات', 'Hours slept'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _save, child: Text(tr('حفظ', 'Save'))),
                  ],
                ),
                const SizedBox(height: 6),
                Text('${tr('الهدف المقترح', 'Reference goal')}: $targetNow ${tr('ساعات', 'hours')}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(tr('آخر 7 أيام', 'Last 7 days'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Text('${recorded.length}/7'),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 120,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final x in week)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  height: (x.hours / maxH * 90).clamp(4, 90).toDouble(),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.primary,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(x.label, style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('هدف النوم', 'Sleep target'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _target,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(hintText: '$targetNow', border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: _saveTarget, child: Text(tr('حفظ الهدف', 'Save target'))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stat(String value, String label) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  String _dayName(DateTime d) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const ar = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return (I18n.ar ? ar : en)[d.weekday - 1];
  }
}
