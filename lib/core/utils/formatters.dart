import 'package:intl/intl.dart';

/// French display formatting helpers.
abstract final class Fmt {
  static final _time = DateFormat('HH:mm:ss');
  static final _dateTime = DateFormat('dd/MM HH:mm');

  /// `36,9` — decimal comma, as used in French medical displays.
  static String temperature(double? v) =>
      v == null ? '—' : v.toStringAsFixed(1).replaceAll('.', ',');

  static String spo2(double? v) => v == null ? '—' : v.round().toString();

  static String clockTime(DateTime t) => _time.format(t.toLocal());

  /// `17/12 23:41`, for alarms of an earlier session.
  static String dateTime(DateTime t) => _dateTime.format(t.toLocal());

  /// `1:42` style countdown.
  static String countdown(Duration d) {
    final s = d.inSeconds.clamp(0, 359999);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// `00:42`, `1 h 05` ... duration since an alarm started.
  static String elapsed(Duration d) {
    if (d.isNegative) d = Duration.zero;
    if (d.inHours > 0) {
      return '${d.inHours} h ${(d.inMinutes % 60).toString().padLeft(2, '0')}';
    }
    return '${d.inMinutes.toString().padLeft(2, '0')}:'
        '${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  /// "il y a 3 s" / "il y a 2 min".
  static String ago(Duration d) {
    if (d.inSeconds < 1) return "à l'instant";
    if (d.inSeconds < 60) return 'il y a ${d.inSeconds} s';
    if (d.inMinutes < 60) return 'il y a ${d.inMinutes} min';
    return 'il y a ${d.inHours} h';
  }
}
