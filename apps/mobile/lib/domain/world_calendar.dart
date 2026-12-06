class WorldDate {
  const WorldDate({required this.absoluteDay, required this.eraName, required this.year, required this.month, required this.day, required this.season});
  final int absoluteDay;
  final String eraName;
  final int year;
  final int month;
  final int day;
  final String season;
  String get display => '$eraName·第${_chineseNumber(year)}年${_chineseNumber(month)}月${_chineseNumber(day)}日';
}

class WorldCalendar {
  const WorldCalendar({this.eraName = '万道纪元', this.daysPerMonth = 30, this.monthsPerYear = 12})
      : assert(eraName != ''), assert(daysPerMonth > 0), assert(monthsPerYear > 0);
  final String eraName;
  final int daysPerMonth;
  final int monthsPerYear;
  int get daysPerYear => daysPerMonth * monthsPerYear;

  WorldDate dateAt(int absoluteDay) {
    if (absoluteDay < 1) throw ArgumentError.value(absoluteDay, 'absoluteDay');
    final zeroBased = absoluteDay - 1;
    final year = zeroBased ~/ daysPerYear + 1;
    final dayOfYear = zeroBased % daysPerYear;
    final month = dayOfYear ~/ daysPerMonth + 1;
    final day = dayOfYear % daysPerMonth + 1;
    final seasonIndex = (dayOfYear * 4 ~/ daysPerYear).clamp(0, 3);
    const seasons = ['春', '夏', '秋', '冬'];
    return WorldDate(absoluteDay: absoluteDay, eraName: eraName, year: year, month: month, day: day, season: seasons[seasonIndex]);
  }

  int ageInYears({required int birthDay, required int currentDay}) {
    if (currentDay < 1 || currentDay < birthDay) throw ArgumentError('出生日期或当前纪年无效');
    return (currentDay - birthDay) ~/ daysPerYear;
  }

  String format(int absoluteDay) {
    final date = dateAt(absoluteDay);
    return '${date.display} · ${date.season}季';
  }
}

String _chineseNumber(int value) {
  const digits = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
  if (value < 10) return digits[value];
  if (value < 20) return '十${value == 10 ? '' : digits[value % 10]}';
  if (value < 100) {
    final tens = value ~/ 10;
    final ones = value % 10;
    return '${digits[tens]}十${ones == 0 ? '' : digits[ones]}';
  }
  return value.toString();
}
