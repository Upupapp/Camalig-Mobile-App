/// Dates for demo data, always relative to today, so the demo never goes
/// stale: an "upcoming" event stays upcoming, a request filed "3 days ago"
/// stays 3 days old, whenever the app is opened.
class DemoClock {
  DemoClock._();

  static DateTime get now => DateTime.now();

  /// Midnight today plus [days] (negative for the past).
  static DateTime day(int days) {
    final n = now;
    return DateTime(n.year, n.month, n.day).add(Duration(days: days));
  }

  /// The year of the day [days] from today: a record is numbered in the
  /// year it was filed (`CAM-DOC-2026-...`) and keeps that year as it ages.
  static int year(int days) => day(days).year;

  /// `2026-12-05`.
  static String ymd(int days) {
    final d = day(days);
    return '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
  }

  /// `2026-12-05T09:30:00+08:00` — Philippine time, as the server sends it.
  static String iso(int days, {int hour = 9, int minute = 0}) => '${ymd(days)}T${_two(hour)}:${_two(minute)}:00+08:00';

  /// [iso] for a moment [minutes] before now (for "just now" style rows).
  static String minutesAgo(int minutes) {
    final t = now.subtract(Duration(minutes: minutes));
    return '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}T${_two(t.hour)}:${_two(t.minute)}:00+08:00';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
