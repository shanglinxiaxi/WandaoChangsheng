import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/archive_library.dart';
import 'package:wandao_changsheng/domain/civilization_chronicle.dart';
import 'package:wandao_changsheng/domain/philosophy.dart';

void main() {
  test('Chinese classics remain the primary archive collection', () {
    expect(ArchiveLibrary.chineseCore.length, greaterThanOrEqualTo(8));
    expect(
      ArchiveLibrary.chineseCore.every((book) => book.region == ArchiveRegion.china),
      isTrue,
    );
  });

  test('comparative archive marks Indus script as undeciphered', () {
    final indus = ArchiveLibrary.books.singleWhere(
      (book) => book.id == 'indus_script',
    );
    expect(indus.summary, contains('尚无学界共识'));
    expect(indus.gameUse, contains('不生成伪造'));
  });

  test('every philosophy path describes both benefit and cost', () {
    expect(PhilosophySystem.doctrines, isNotEmpty);
    for (final doctrine in PhilosophySystem.doctrines) {
      expect(doctrine.benefit, isNotEmpty);
      expect(doctrine.cost, isNotEmpty);
    }
  });

  test('China is the mainline and other ancient cultures are comparison data', () {
    expect(CivilizationChronicle.chineseMainline, isNotEmpty);
    expect(
      CivilizationChronicle.chineseMainline.every((era) => era.chinaCentral),
      isTrue,
    );
    expect(
      CivilizationChronicle.comparisonCultures.every((era) => !era.chinaCentral),
      isTrue,
    );
  });
}
