// Settings and account, ported from the web routes.settings (general, levels, backup, about) and the account area.
import 'package:flutter/material.dart';

import '../core/achievements.dart';
import '../core/appearance.dart';
import '../core/app_state.dart';
import '../core/backup.dart';
import '../core/cloud.dart';
import '../core/db.dart';
import '../core/i18n.dart';
import '../core/rewards.dart';
import '../core/util.dart';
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
  const SettingsPage({super.key, required this.app});
  final AppState app;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _country;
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
    _country = TextEditingController(text: (p['country'] ?? '').toString());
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
    _country.dispose();
    _region.dispose();
    super.dispose();
  }

  void _saveGeneral() {
    final p = _prefs(widget.app);
    p['country'] = _country.text.trim();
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
        _country.text = (p['country'] ?? '').toString();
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
    final radius = (appPrefs['radius'] ?? 'medium').toString();
    final goalsDone = listOf(app.db, 'goals')
        .where((g) => g['done'] == true || ((g['progress'] ?? 0) as num) >= 100)
        .length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('settings'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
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
        ),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            title: Text(I18n.t('dark_mode')),
            value: app.db['dark'] == true,
            onChanged: (v) => app.setDark(v),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(I18n.t('set_general'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(I18n.t('set_general_desc'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                TextField(
                  controller: _country,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: I18n.t('set_country'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _region,
                  maxLength: 100,
                  decoration: InputDecoration(labelText: I18n.t('set_region'), border: const OutlineInputBorder()),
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
        ),
        Card(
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
              ],
            ),
          ),
        ),
        Card(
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
        ),
        Card(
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
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(I18n.t('set_about')),
            subtitle: Text(ar ? 'تطبيق xamyday (نسخة Dart)' : 'xamyday app (Dart build)'),
          ),
        ),
      ],
    );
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

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(text: ((widget.app.db['auth'] as Map)['username'] ?? '').toString());
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  void _saveUsername() {
    final auth = widget.app.db['auth'] as Map;
    auth['username'] = _username.text.trim();
    widget.app.save();
    showToast(context, I18n.t('set_saved'));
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
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(I18n.t('account'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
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
                  TextField(
                    controller: _username,
                    maxLength: 60,
                    decoration: InputDecoration(labelText: I18n.t('set_username'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _saveUsername, child: Text(I18n.t('save'))),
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
    );
  }
}
