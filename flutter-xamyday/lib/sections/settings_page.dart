// Settings and account, ported from the web routes.settings (general, levels, backup, about) and the account area.
import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/appearance.dart';
import '../core/clock.dart';
import '../core/countries.dart';
import '../core/app_state.dart';
import '../core/backup.dart';
import '../core/cloud.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/notify.dart';
import '../core/rewards.dart';
import '../core/util.dart';
import '../core/ui_kit.dart';
import 'common.dart';

int _asInt(Object? v) => v is num ? v.toInt() : 0;

/// Web updateLevels(): seconds of tracked use in the last 7 days (today and the 6 days before).
int _weekUsageSeconds(Map<String, dynamic> db) {
  final daily = db['usageDaily'];
  if (daily is! Map) return 0;
  final now = DateTime.now();
  var sum = 0;
  for (var i = 0; i < 7; i++) {
    sum += _asInt(daily[todayKey(DateTime(now.year, now.month, now.day - i))]);
  }
  return sum;
}

Map<String, dynamic> _prefs(AppState app) {
  if (app.db['preferences'] is! Map) app.db['preferences'] = <String, dynamic>{};
  return app.db['preferences'] as Map<String, dynamic>;
}

String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay _parseHhmm(String s) {
  final parts = s.split(':');
  var h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 6;
  var m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  if (h < 0 || h > 23) h = 6;
  if (m < 0 || m > 59) m = 0;
  return TimeOfDay(hour: h, minute: m);
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.app, this.category});
  final AppState app;
  /// null: the settings hub; otherwise one category page (appearance, general, ...).
  final String? category;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late String _countryCode;
  late bool _usePhone;
  late bool _twelve;
  late String _zone;
  late final TextEditingController _hour;
  late final TextEditingController _minute;
  late final TextEditingController _region;
  late String _dayStart;
  late String _waterUnit;
  late String _completionMode;
  late int _normalPoints;
  late String _tableStyle;
  late String _weekStart;
  late String _dateFormat;
  late String _taskView;

  @override
  void initState() {
    super.initState();
    final p = _prefs(widget.app);
    _syncFromPrefs();
    _hour = TextEditingController(text: clockHourAdj(widget.app.db).toString());
    _minute = TextEditingController(text: clockMinuteAdj(widget.app.db).toString());
    _region = TextEditingController(text: (p['region'] ?? '').toString());
    _dayStart = (p['healthDayStart'] ?? '06:00').toString();
    _waterUnit = (p['healthWaterUnit'] ?? 'ml').toString();
    _completionMode = (p['lifeCompletionMode'] ?? 'manual').toString();
    _normalPoints = p['lifeNormalPoints'] == 20 ? 20 : 10;
    final ts = (p['tableStyle'] ?? 'default').toString();
    _tableStyle = const ['default', 'striped', 'bordered'].contains(ts) ? ts : 'default';
    final ws = (p['weekStart'] ?? 'sunday').toString();
    _weekStart = const ['sunday', 'monday', 'saturday'].contains(ws) ? ws : 'sunday';
    final df = (p['dateFormat'] ?? 'auto').toString();
    _dateFormat = const ['auto', 'dmy', 'mdy', 'ymd'].contains(df) ? df : 'auto';
    final tv = (p['taskView'] ?? 'list').toString();
    _taskView = const ['list', 'compact', 'grid'].contains(tv) ? tv : 'list';
  }

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    _region.dispose();
    super.dispose();
  }

  void _saveGeneral() {
    final p = _prefs(widget.app);
    p['countryCode'] = _countryCode;
    p['country'] = _countryCode;
    p['region'] = _region.text.trim();
    p['healthDayStart'] = _dayStart;
    p['healthWaterUnit'] = _waterUnit;
    p['lifeCompletionMode'] = _completionMode;
    p['lifeNormalPoints'] = _normalPoints;
    p['tableStyle'] = _tableStyle;
    p['weekStart'] = _weekStart;
    p['dateFormat'] = _dateFormat;
    p['taskView'] = _taskView;
    widget.app.save();
    showToast(context, I18n.t('set_saved'));
  }

  /// Loads the country, clock and section state from preferences (also after a backup restore).
  void _syncFromPrefs() {
    final p = _prefs(widget.app);
    final code = (p['countryCode'] ?? p['country'] ?? '').toString();
    _countryCode = countryCodes.contains(code) ? code : '';
    _usePhone = clockUsePhoneTime(widget.app.db);
    _twelve = clockTwelveHour(widget.app.db);
    _zone = clockZone(widget.app.db);
  }

  /// Web persist(): the clock settings save as soon as they change; manual offsets are clamped (±999 h, ±59 min).
  void _persistClock() {
    final p = _prefs(widget.app);
    p['timeZone'] = _zone;
    p['clockFormat'] = _twelve ? '12' : '24';
    p['usePhoneTime'] = _usePhone;
    if (_usePhone) {
      p['hourAdjustment'] = 0;
      p['minuteAdjustment'] = 0;
      p['timeOffsetMinutes'] = 0;
      _hour.text = '0';
      _minute.text = '0';
    } else {
      final h = int.tryParse(_hour.text.trim());
      final m = int.tryParse(_minute.text.trim());
      if (h == null || m == null) return;
      final hh = h.clamp(-999, 999).toInt();
      final mm = m.clamp(-59, 59).toInt();
      p['hourAdjustment'] = hh;
      p['minuteAdjustment'] = mm;
      p['timeOffsetMinutes'] = hh * 60 + mm;
    }
    widget.app.save();
    setState(() {});
  }

  /// Appearance settings apply at once (web applyPreferences): save, then the app rebuilds its theme.
  void _setPref(Map<String, dynamic> p, String key, String value) {
    p[key] = value;
    widget.app.save();
    setState(() {});
  }

  Future<void> _pickDayStart() async {
    final picked = await showTimePicker(context: context, initialTime: _parseHhmm(_dayStart));
    if (picked != null) setState(() => _dayStart = _hhmm(picked));
  }

  Future<void> _export() async {
    try {
      final path = await exportBackup(widget.app);
      if (mounted) showToast(context, '${I18n.t('set_export_done')}: $path');
    } catch (_) {
      if (mounted) showToast(context, I18n.t('set_export_failed'));
    }
  }

  Future<void> _import() async {
    Map<String, dynamic>? data;
    try {
      data = await pickBackup();
    } on BackupException catch (e) {
      if (mounted) {
        showToast(context, I18n.t(e.message == 'size'
            ? 'set_import_size'
            : e.message == 'schema'
                ? 'set_import_schema'
                : 'set_import_invalid'));
      }
      return;
    } catch (_) {
      if (mounted) showToast(context, I18n.t('set_import_invalid'));
      return;
    }
    if (data == null || !mounted) return;
    final ok = await confirmDialog(context, I18n.t('set_import'), I18n.t('set_import_confirm'));
    if (!ok) return;
    try {
      await restoreBackup(widget.app, data);
      if (mounted) {
        final p = _prefs(widget.app);
        _syncFromPrefs();
        _hour.text = clockHourAdj(widget.app.db).toString();
        _minute.text = clockMinuteAdj(widget.app.db).toString();
        _region.text = (p['region'] ?? '').toString();
        showToast(context, I18n.t('set_import_done'));
        setState(() {});
      }
    } catch (_) {
      if (mounted) showToast(context, I18n.t('set_import_failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final ar = I18n.ar;
    final points = Rewards.balance(app.db);
    final level = levelOf(points);
    final achState = app.db['achievements'];
    final unlocked = (achState is Map && achState['unlocked'] is List) ? (achState['unlocked'] as List).length : 0;
    final usageSeconds = _asInt(app.db['usageSeconds']);
    final dailyTotal = app.db['usageDaily'] is Map
        ? (app.db['usageDaily'] as Map).values.fold<int>(0, (a, v) => a + _asInt(v))
        : 0;
    final usageTotal = usageSeconds > dailyTotal ? usageSeconds : dailyTotal;
    final usageWeek = _weekUsageSeconds(app.db);
    final appPrefs = _prefs(app);
    final accent = (appPrefs['accent'] ?? 'blue').toString();
    final fontSize = (appPrefs['fontSize'] ?? 'medium').toString();
    final titleAccent = (appPrefs['titleAccent'] ?? 'auto').toString();
    final animSpeed = (appPrefs['animSpeed'] ?? 'normal').toString();
    final radius = (appPrefs['radius'] ?? 'medium').toString();
    final goalsDone = listOf(app.db, 'goals')
        .where((g) => g['done'] == true || ((g['progress'] ?? 0) as num) >= 100)
        .length;

    final items = <(String, Widget)>[
        ('appearance', Card(
          child: ListTile(
            leading: const Icon(Icons.translate),
            title: Text(I18n.t('language')),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ar', label: Text('العربية')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {I18n.lang},
              onSelectionChanged: (s) => app.setLanguage(s.first),
            ),
          ),
        )),
        ('appearance', Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.dark_mode_outlined),
                const SizedBox(width: 10),
                Text(I18n.t('theme_mode'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 'system', icon: const Icon(Icons.phone_android_rounded), label: Text(I18n.t('theme_system'))),
                    ButtonSegment(value: 'light', icon: const Icon(Icons.light_mode_rounded), label: Text(I18n.t('theme_light'))),
                    ButtonSegment(value: 'dark', icon: const Icon(Icons.dark_mode_rounded), label: Text(I18n.t('theme_dark'))),
                  ],
                  selected: {themeModeOf(app.db)},
                  onSelectionChanged: (s) => app.setThemeMode(s.first),
                ),
              ),
            ]),
          ),
        )),
        ('general', Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(I18n.t('set_general'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('set_general_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _countryCode,
                  decoration: InputDecoration(labelText: I18n.t('set_country'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                  items: [
                    DropdownMenuItem(value: '', child: Text(I18n.t('clk_pick_country'))),
                    for (final c in countryCodes)
                      DropdownMenuItem(value: c, child: Text(I18n.ar ? countryNamesAr[c]! : countryNamesEn[c]!)),
                  ],
                  onChanged: (v) => setState(() => _countryCode = v ?? ''),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _region,
                  maxLength: 100,
                  decoration: InputDecoration(labelText: I18n.t('set_region'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                ),
                const SizedBox(height: 8),
                Text(I18n.t('clk_title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('clk_sub'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                _ClockPreview(app: widget.app),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('clk_phone')),
                  subtitle: Text(I18n.t('clk_phone_sub')),
                  value: _usePhone,
                  onChanged: (v) {
                    setState(() => _usePhone = v);
                    _persistClock();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('clk_format')),
                  trailing: DropdownButton<bool>(
                    value: _twelve,
                    items: [
                      DropdownMenuItem(value: false, child: Text(I18n.t('clk_24'))),
                      DropdownMenuItem(value: true, child: Text(I18n.t('clk_12'))),
                    ],
                    onChanged: (v) {
                      setState(() => _twelve = v ?? false);
                      _persistClock();
                    },
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hour,
                        enabled: !_usePhone,
                        keyboardType: const TextInputType.numberWithOptions(signed: true),
                        decoration: InputDecoration(labelText: I18n.t('clk_hour'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                        onChanged: (_) => _persistClock(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _minute,
                        enabled: !_usePhone,
                        keyboardType: const TextInputType.numberWithOptions(signed: true),
                        decoration: InputDecoration(labelText: I18n.t('clk_minute'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                        onChanged: (_) => _persistClock(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _zone,
                  decoration: InputDecoration(labelText: I18n.t('clk_zone'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                  items: [
                    DropdownMenuItem(value: '', child: Text(I18n.t('clk_device_zone'))),
                    for (final z in {...zoneList(), if (_zone.isNotEmpty) _zone})
                      DropdownMenuItem(value: z, child: Text(z)),
                  ],
                  onChanged: (v) {
                    setState(() => _zone = v ?? '');
                    _persistClock();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(I18n.t('clk_zone_sub'), style: const TextStyle(fontSize: 12)),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('set_day_start')),
                  subtitle: Text(I18n.t('set_day_start_hint')),
                  trailing: TextButton(onPressed: _pickDayStart, child: Text(_dayStart)),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('set_water_unit')),
                  trailing: DropdownButton<String>(
                    value: _waterUnit,
                    items: const [
                      DropdownMenuItem(value: 'ml', child: Text('ml')),
                      DropdownMenuItem(value: 'l', child: Text('L')),
                    ],
                    onChanged: (v) => setState(() => _waterUnit = v ?? 'ml'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('set_completion')),
                  trailing: DropdownButton<String>(
                    value: _completionMode,
                    items: [
                      DropdownMenuItem(value: 'manual', child: Text(I18n.t('set_completion_manual'))),
                      DropdownMenuItem(value: 'auto-achievement', child: Text(I18n.t('set_completion_auto'))),
                      DropdownMenuItem(value: 'normal', child: Text(I18n.t('set_completion_normal'))),
                    ],
                    onChanged: (v) => setState(() => _completionMode = v ?? 'manual'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('set_normal_points')),
                  trailing: DropdownButton<int>(
                    value: _normalPoints,
                    items: const [
                      DropdownMenuItem(value: 10, child: Text('10')),
                      DropdownMenuItem(value: 20, child: Text('20')),
                    ],
                    onChanged: (v) => setState(() => _normalPoints = v ?? 10),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('table_view')),
                  subtitle: Text(I18n.t('table_view_sub')),
                  trailing: DropdownButton<String>(
                    value: _tableStyle,
                    items: [
                      DropdownMenuItem(value: 'default', child: Text(I18n.t('table_default'))),
                      DropdownMenuItem(value: 'striped', child: Text(I18n.t('table_striped'))),
                      DropdownMenuItem(value: 'bordered', child: Text(I18n.t('table_bordered'))),
                    ],
                    onChanged: (v) => setState(() => _tableStyle = v ?? 'default'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('week_start')),
                  trailing: DropdownButton<String>(
                    value: _weekStart,
                    items: [
                      DropdownMenuItem(value: 'sunday', child: Text(I18n.t('week_sunday'))),
                      DropdownMenuItem(value: 'monday', child: Text(I18n.t('week_monday'))),
                      DropdownMenuItem(value: 'saturday', child: Text(I18n.t('week_saturday'))),
                    ],
                    onChanged: (v) => setState(() => _weekStart = v ?? 'sunday'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('date_format')),
                  trailing: DropdownButton<String>(
                    value: _dateFormat,
                    items: [
                      DropdownMenuItem(value: 'auto', child: Text(I18n.t('date_auto'))),
                      const DropdownMenuItem(value: 'dmy', child: Text('DD/MM/YYYY')),
                      const DropdownMenuItem(value: 'mdy', child: Text('MM/DD/YYYY')),
                      const DropdownMenuItem(value: 'ymd', child: Text('YYYY-MM-DD')),
                    ],
                    onChanged: (v) => setState(() => _dateFormat = v ?? 'auto'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('task_view')),
                  subtitle: Text(I18n.t('task_view_sub')),
                  trailing: DropdownButton<String>(
                    value: _taskView,
                    items: [
                      DropdownMenuItem(value: 'list', child: Text(I18n.t('task_list'))),
                      DropdownMenuItem(value: 'compact', child: Text(I18n.t('task_compact'))),
                      DropdownMenuItem(value: 'grid', child: Text(I18n.t('task_grid'))),
                    ],
                    onChanged: (v) => setState(() => _taskView = v ?? 'list'),
                  ),
                ),
                FilledButton(onPressed: _saveGeneral, child: Text(I18n.t('save'))),
              ],
            ),
          ),
        )),
        ('appearance', Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(I18n.t('ap_color'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('ap_color_sub'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in accents.keys)
                      Tooltip(
                        message: ar ? accentNames[k]![0] : accentNames[k]![1],
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _setPref(_prefs(app), 'accent', k),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [hexColor(accents[k]!.p1), hexColor(accents[k]!.p2)],
                              ),
                              border: Border.all(
                                color: accent == k ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(I18n.t('ap_font'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('ap_font_sub'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'small', label: Text(I18n.t('ap_font_small'))),
                    ButtonSegment(value: 'medium', label: Text(I18n.t('ap_font_medium'))),
                    ButtonSegment(value: 'large', label: Text(I18n.t('ap_font_large'))),
                  ],
                  selected: {fontSize},
                  onSelectionChanged: (v) => _setPref(_prefs(app), 'fontSize', v.first),
                ),
                const SizedBox(height: 14),
                Text(I18n.t('ap_radius'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'sharp', label: Text(I18n.t('ap_radius_sharp'))),
                    ButtonSegment(value: 'medium', label: Text(I18n.t('ap_radius_medium'))),
                    ButtonSegment(value: 'round', label: Text(I18n.t('ap_radius_round'))),
                  ],
                  selected: {radius},
                  onSelectionChanged: (v) => _setPref(_prefs(app), 'radius', v.first),
                ),
                const SizedBox(height: 14),
                Text(I18n.t('ap_title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('ap_title_sub'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'auto', label: Text(I18n.t('ap_title_auto'))),
                    ButtonSegment(value: 'custom', label: Text(I18n.t('ap_title_custom'))),
                  ],
                  selected: {titleAccent},
                  onSelectionChanged: (v) => _setPref(_prefs(app), 'titleAccent', v.first),
                ),
                if (titleAccent == 'custom') ...[
                  const SizedBox(height: 8),
                  Text(I18n.t('ap_title_custom_sub'), style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in accents.keys)
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            _prefs(app)['titleCustom1'] = accents[k]!.p1;
                            _prefs(app)['titleCustom2'] = accents[k]!.p2;
                            app.save();
                            setState(() {});
                          },
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [hexColor(accents[k]!.p1), hexColor(accents[k]!.p2)]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('ap_gloss')),
                  subtitle: Text(I18n.t('ap_gloss_sub')),
                  value: appPrefs['gloss'] != false,
                  onChanged: (v) {
                    appPrefs['gloss'] = v;
                    app.save();
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(I18n.t('ap_anim')),
                  subtitle: Text(I18n.t('ap_anim_sub')),
                  value: animationsOn(app.db),
                  onChanged: (v) {
                    appPrefs['animations'] = v;
                    app.save();
                    setState(() {});
                  },
                ),
                Text(I18n.t('ap_speed'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'fast', label: Text(I18n.t('ap_speed_fast'))),
                    ButtonSegment(value: 'normal', label: Text(I18n.t('ap_speed_normal'))),
                    ButtonSegment(value: 'slow', label: Text(I18n.t('ap_speed_slow'))),
                  ],
                  selected: {animSpeed},
                  onSelectionChanged: (v) => _setPref(_prefs(app), 'animSpeed', v.first),
                ),
              ],
            ),
          ),
        )),
        ('stats', Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(I18n.t('set_levels'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text('${I18n.t('set_points_total')}: $points'),
                Text('${I18n.t('set_level_now')}: ${level.level}'),
                Text('${I18n.t('set_points_next')}: ${level.next}'),
                Text('${I18n.t('set_goals_done')}: $goalsDone'),
                Text('${I18n.t('set_badges')}: $unlocked/${badges.length}'),
                const SizedBox(height: 12),
                Text(I18n.t('usage_analytics'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${I18n.t('usage_total')}: ${formatDuration(usageTotal * 1000, ar)}'),
                Text('${I18n.t('usage_week')}: ${formatDuration(usageWeek * 1000, ar)}'),
                Text('${I18n.t('usage_points')}: ${(usageSeconds ~/ 600) * 5}'),
                Text(I18n.t('usage_note'), style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        )),
        ('data', Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(I18n.t('set_backup'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('set_backup_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _export,
                  icon: const Icon(Icons.file_download_outlined),
                  label: Text(I18n.t('set_export')),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _import,
                  icon: const Icon(Icons.file_upload_outlined),
                  label: Text(I18n.t('set_import')),
                ),
              ],
            ),
          ),
        )),
        ('notifications', Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.alarm_rounded),
              title: Text(I18n.t('set_notify')),
              subtitle: Text(I18n.t('set_notify_sub')),
              value: (widget.app.db['preferences'] as Map)['taskAlerts'] != false,
              onChanged: _setTaskAlerts,
            ),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(I18n.t('exact_alarm')),
              subtitle: Text(I18n.t('exact_alarm_desc')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final ok = await Reminders.requestExactAlarms();
                await Reminders.syncTasks(widget.app.db);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? I18n.t('exact_alarm') : I18n.t('exact_alarm_desc')),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(I18n.t('notif_test')),
              trailing: const Icon(Icons.send_rounded),
              onTap: () async {
                final ok = await Reminders.showTest('xamyday', I18n.t('notif_test_body'));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? I18n.t('notif_test') : I18n.t('notif_overdue')),
                ));
              },
            ),
          ]),
        )),
        ('about', Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(I18n.t('set_about')),
            subtitle: Text(ar ? 'تطبيق xamyday (نسخة Dart)' : 'xamyday app (Dart build)'),
          ),
        )),
    ];
    if (widget.category == null) return _hub(context);
    final shown = [for (final e in items) if (e.$1 == widget.category) e.$2];
    return Scaffold(
      appBar: AppBar(title: Text(I18n.t(_catKey(widget.category!)))),
      body: ResponsiveBody(child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 120), children: shown)),
    );
  }

  String _catKey(String cat) => 'set_cat_$cat';

  Future<void> _setTaskAlerts(bool on) async {
    (widget.app.db['preferences'] as Map)['taskAlerts'] = on;
    widget.app.save();
    if (on) await Reminders.requestPermission();
    setState(() {});
  }

  /// Settings hub: one row per category; each row opens its own page.
  Widget _hub(BuildContext context) {
    const cats = <(String, IconData)>[
      ('appearance', Icons.palette_outlined),
      ('general', Icons.tune_rounded),
      ('notifications', Icons.notifications_active_outlined),
      ('stats', Icons.emoji_events_outlined),
      ('data', Icons.storage_rounded),
      ('about', Icons.info_outline_rounded),
    ];
    return ResponsiveBody(child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        GradientHeader(
          title: I18n.t('settings'),
          subtitle: I18n.t('set_hub_sub'),
          icon: Icons.tune_rounded,
          colors: titleColors(widget.app.db),
        ),
        const SizedBox(height: 14),
        for (final (i, c) in cats.indexed)
          SlideFadeIn(index: i, child: Card(
            child: ListTile(
              leading: Icon(c.$2),
              title: Text(I18n.t(_catKey(c.$1))),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SettingsPage(app: widget.app, category: c.$1),
              )),
            ),
          )),
        SlideFadeIn(index: cats.length, child: Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(I18n.t('account')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => AccountPage(app: widget.app),
            )),
          ),
        )),
      ],
    ));
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.app});
  final AppState app;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _username;
  late final TextEditingController _job;
  late final TextEditingController _bio;
  late String _education;

  @override
  void initState() {
    super.initState();
    final db = widget.app.db;
    final profile = db['profile'] is Map ? db['profile'] as Map : const {};
    _username = TextEditingController(text: ((db['auth'] as Map)['username'] ?? '').toString());
    _job = TextEditingController(text: (profile['job'] ?? '').toString());
    _bio = TextEditingController(text: (profile['bio'] ?? '').toString());
    final edu = (profile['education'] ?? '').toString();
    _education = const ['1', '2', '3', '4', '5', '6', '7'].contains(edu) ? edu : '';
  }

  @override
  void dispose() {
    _username.dispose();
    _job.dispose();
    _bio.dispose();
    super.dispose();
  }

  /// Web account save: the display name is required; job, education and bio are stored in db.profile.
  void _saveProfile() {
    final name = _username.text.trim();
    if (name.isEmpty) {
      showToast(context, I18n.t('acc_need_name'));
      return;
    }
    final db = widget.app.db;
    (db['auth'] as Map)['username'] = name;
    db['profile'] = {
      'job': _job.text.trim(),
      'education': _education,
      'bio': _bio.text.trim(),
    };
    widget.app.save();
    showToast(context, I18n.t('set_saved'));
    setState(() {});
  }

  /// Web account stats: days since first launch (mylife_first_seen), and total tracked use (usage total as in levels).
  int _daysSinceJoining() {
    final first = widget.app.db['firstSeen'];
    if (first is! num) return 1;
    final days = (DateTime.now().millisecondsSinceEpoch - first.toInt()) ~/ 86400000 + 1;
    return days < 1 ? 1 : days;
  }

  int _usageTotalSeconds() {
    final db = widget.app.db;
    final secs = _asInt(db['usageSeconds']);
    final daily = db['usageDaily'] is Map
        ? (db['usageDaily'] as Map).values.fold<int>(0, (a, v) => a + _asInt(v))
        : 0;
    return secs > daily ? secs : daily;
  }

  Future<void> _resetPassword(String email) async {
    try {
      await Cloud.sendPasswordReset(email);
      if (mounted) showToast(context, I18n.t('set_password_reset_done'));
    } on CloudException {
      if (mounted) showToast(context, I18n.t('set_password_reset_failed'));
    }
  }

  String _syncLabel(String s) {
    switch (s) {
      case 'syncing':
        return I18n.t('set_sync_syncing');
      case 'synced':
        return I18n.t('set_sync_synced');
      case 'failed':
        return I18n.t('set_sync_failed');
      case 'offline':
        return I18n.t('set_sync_offline');
      default:
        return I18n.t('set_sync_off');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final auth = app.db['auth'] as Map;
    final signedIn = auth['isLoggedIn'] == true;
    final email = (auth['email'] ?? '').toString();
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => ResponsiveBody(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          GradientHeader(
            title: I18n.t('account'),
            subtitle: signedIn ? email : I18n.t('skip_login'),
            icon: Icons.person_rounded,
            colors: titleColors(app.db),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person),
              title: Text(signedIn ? '${I18n.t('signed_in_as')}: $email' : I18n.t('skip_login')),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(I18n.t('acc_optional'), style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _AccountStat(
                          value: '${_daysSinceJoining()}',
                          label: I18n.t('acc_days'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AccountStat(
                          value: formatDuration(_usageTotalSeconds() * 1000, I18n.ar),
                          label: I18n.t('acc_total_time'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(I18n.t('acc_details'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _username,
                    maxLength: 60,
                    decoration: InputDecoration(labelText: I18n.t('acc_name'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _job,
                    maxLength: 100,
                    decoration: InputDecoration(
                      labelText: I18n.t('acc_job'),
                      hintText: I18n.t('acc_job_hint'),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _education,
                    decoration: InputDecoration(labelText: I18n.t('acc_edu'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
                    items: [
                      DropdownMenuItem(value: '', child: Text(I18n.t('acc_edu_pick'))),
                      for (var i = 0; i < 7; i++)
                        DropdownMenuItem(
                          value: '${i + 1}',
                          child: Text(I18n.ar ? _eduAr[i] : _eduEn[i]),
                        ),
                    ],
                    onChanged: (v) => setState(() => _education = v ?? ''),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _bio,
                    maxLength: 240,
                    minLines: 3,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: I18n.t('acc_bio'),
                      hintText: I18n.t('acc_bio_hint'),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _saveProfile, child: Text(I18n.t('acc_save'))),
                ],
              ),
            ),
          ),
          if (signedIn) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_sync_outlined),
                title: Text(I18n.t('set_sync')),
                subtitle: Text(_syncLabel(app.syncStatus)),
                trailing: TextButton(
                  onPressed: app.syncStatus == 'syncing' ? null : () => app.pushToCloud(),
                  child: Text(I18n.t('set_sync_now')),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.mark_email_read_outlined),
                title: Text(I18n.t('set_password_reset')),
                subtitle: Text(email.isEmpty ? I18n.t('set_no_email') : email),
                onTap: email.isEmpty ? null : () => _resetPassword(email),
              ),
            ),
          ],
          Card(
            child: ListTile(
              leading: const Icon(Icons.restart_alt),
              title: Text(I18n.t('reset_account')),
              onTap: () async {
                final ok = await confirmDialog(context, I18n.t('reset_account'), I18n.t('reset_account_msg'));
                if (!ok) return;
                app.resetData();
                if (context.mounted) showToast(context, I18n.t('reset_done'));
              },
            ),
          ),
          if (signedIn)
            Card(
              child: ListTile(
                leading: const Icon(Icons.logout),
                title: Text(I18n.t('logout')),
                onTap: () async {
                  final ok = await confirmDialog(context, I18n.t('logout'), I18n.t('logout_confirm'));
                  if (!ok) return;
                  await app.signOut(keepLocal: true);
                },
              ),
            ),
        ],
      ),
      ));
  }
}


/// Web section names (SECTIONS keys). Section 10 is the Calculator.
/// The app clock preview (web mlPreviewClock): updates every second from getDisplayNow().
class _ClockPreview extends StatefulWidget {
  const _ClockPreview({required this.app});
  final AppState app;

  @override
  State<_ClockPreview> createState() => _ClockPreviewState();
}

class _ClockPreviewState extends State<_ClockPreview> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.app.db;
    final zone = clockZone(db);
    final offset = clockUsePhoneTime(db) ? 0 : (_prefs(widget.app)['timeOffsetMinutes'] as num?)?.toInt() ?? 0;
    final caption = (zone.isEmpty ? I18n.t('clk_device_zone') : zone) +
        (offset != 0 ? ' · ${offset > 0 ? '+' : ''}$offset min' : '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          clockText(displayNow(db), twelveHour: clockTwelveHour(db), ar: I18n.ar),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]),
        ),
        Text(caption, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

const _eduAr = ['تعليم أساسي', 'ثانوي', 'دبلوم', 'جامعي', 'دراسات عليا', 'تعليم ذاتي', 'أفضل عدم التحديد'];
const _eduEn = ['Primary education', 'Secondary school', 'Diploma', 'University', 'Postgraduate', 'Self-taught', 'Prefer not to say'];

/// One figure in the account header (web .ml-time-account).
class _AccountStat extends StatelessWidget {
  const _AccountStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: scheme.primary)),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
