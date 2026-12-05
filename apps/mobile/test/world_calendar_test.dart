import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/world_calendar.dart';
import 'package:wandao_changsheng/domain/progression_names.dart';

void main() {
  test('world calendar advances year, month, season and date consistently', () {
    const calendar = WorldCalendar();
    expect(calendar.format(1), '万道纪元·第一年一月一日 · 春季');
    expect(calendar.dateAt(91).season, '夏');
    expect(calendar.dateAt(361).year, 2);
    expect(calendar.dateAt(360).month, 12);
    expect(calendar.dateAt(360).day, 30);
  });
  test('character age is derived from world days rather than device clock', () {
    const calendar = WorldCalendar();
    expect(calendar.ageInYears(birthDay: 1, currentDay: 721), 2);
    expect(() => calendar.ageInYears(birthDay: 20, currentDay: 10), throwsArgumentError);
  });
  test('a character can have a pre-era birth day and age advances with world days', () {
    const calendar = WorldCalendar();
    expect(calendar.ageInYears(birthDay: -6479, currentDay: 1), 18);
    expect(calendar.ageInYears(birthDay: -6479, currentDay: 361), 19);
  });

  test('realm and faction progression names are independent and customizable', () {
    const defaults = ProgressionNames();
    final custom = defaults.copyWith(
      eraName: '太初纪元',
      realmNames: ['凡俗', '灵息', '立基', '金丹', '元神', '神游', '虚境', '合道', '天关', '仙位'],
      factionGradeNames: ['散修', '小门', '宗门', '名门', '巨擘', '圣宗', '道统'],
    );
    expect(custom.eraName, '太初纪元');
    expect(custom.realm(1), '灵息');
    expect(custom.factionGrade(1), '小门');
    expect(custom.factionRank(4), '宗主');
  });
}
