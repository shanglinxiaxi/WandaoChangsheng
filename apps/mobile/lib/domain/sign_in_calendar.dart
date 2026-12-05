/// Calendar helpers use local calendar dates, not elapsed 24-hour periods.
class SignInCalendar {
  const SignInCalendar._();

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static bool isSameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  static int daysBetween(DateTime earlier, DateTime later) {
    final start = DateTime.utc(earlier.year, earlier.month, earlier.day);
    final end = DateTime.utc(later.year, later.month, later.day);
    return end.difference(start).inDays;
  }

  static String dateKey(DateTime value) {
    final date = dateOnly(value);
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
