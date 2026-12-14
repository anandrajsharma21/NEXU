/// Calendar dates for the default NEXU business timezone, Asia/Kolkata.
abstract final class IndiaBusinessTime {
  static const _offset = Duration(hours: 5, minutes: 30);

  static DateTime calendarTime(DateTime instant) =>
      instant.toUtc().add(_offset);

  static DateTime startOfDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).subtract(_offset);
}
