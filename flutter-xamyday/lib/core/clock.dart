// Application clock: the web's getDisplayNow() (life-app/index.html 1311).
// Uses the device clock, then the chosen time zone (IANA name via the timezone package), then the manual
// offset when "use phone time" is off. Changes the app's clock and greeting only; the device clock is unchanged.
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _tzReady = false;

void initTimeZones() {
  if (_tzReady) return;
  tzdata.initializeTimeZones();
  _tzReady = true;
}

/// Web zoneList(): UTC first, then the rest sorted.
List<String> zoneList() {
  initTimeZones();
  final names = tz.timeZoneDatabase.locations.keys.where((z) => z != 'UTC').toList()..sort();
  return ['UTC', ...names];
}

Map<String, dynamic> _prefs(Map<String, dynamic> db) =>
    db['preferences'] is Map ? (db['preferences'] as Map).cast<String, dynamic>() : <String, dynamic>{};

/// Web getDisplayNow(): the returned DateTime's local getters show the application time.
DateTime displayNow(Map<String, dynamic> db) {
  final p = _prefs(db);
  final usePhone = p['usePhoneTime'] != false;
  final manual = usePhone ? 0 : ((p['timeOffsetMinutes'] as num?)?.toInt() ?? 0);
  var wall = DateTime.now();
  final zone = (p['timeZone'] ?? '').toString();
  if (zone.isNotEmpty) {
    try {
      initTimeZones();
      final t = tz.TZDateTime.now(tz.getLocation(zone));
      wall = DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond);
    } catch (_) {
      // Unknown zone name: fall back to device time, as the web does.
    }
  }
  return wall.add(Duration(minutes: manual));
}

String _two(int v) => v.toString().padLeft(2, '0');

/// Clock text in the web's 24 h or 12 h form (western digits, as the web's datetime bar shows).
String clockText(DateTime d, {required bool twelveHour, required bool ar}) {
  if (!twelveHour) return '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final suffix = d.hour < 12 ? (ar ? 'ص' : 'AM') : (ar ? 'م' : 'PM');
  return '$h12:${_two(d.minute)}:${_two(d.second)} $suffix';
}

/// Normalised clock preferences as the web stores them.
bool clockUsePhoneTime(Map<String, dynamic> db) => _prefs(db)['usePhoneTime'] != false;
bool clockTwelveHour(Map<String, dynamic> db) => _prefs(db)['clockFormat'] == '12';
int clockHourAdj(Map<String, dynamic> db) => ((_prefs(db)['hourAdjustment'] as num?)?.toInt() ?? 0);
int clockMinuteAdj(Map<String, dynamic> db) => ((_prefs(db)['minuteAdjustment'] as num?)?.toInt() ?? 0);
String clockZone(Map<String, dynamic> db) => (_prefs(db)['timeZone'] ?? '').toString();
