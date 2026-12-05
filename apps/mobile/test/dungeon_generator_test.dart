import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/dungeon.dart';
import 'package:wandao_changsheng/domain/dungeon_forge.dart';
import 'package:wandao_changsheng/domain/dungeon_generator.dart';

void main() {
  group('DungeonGenerator', () {
    test('same seed produces same dungeon', () {
      final generator = DungeonGenerator();
      final first = generator.generate(20261203);
      final second = generator.generate(20261203);
      expect(first.id, second.id);
      expect(first.ecology, second.ecology);
      expect(first.resources, second.resources);
      expect(first.danger, second.danger);
    });

    test('negative seeds are normalized before persistence', () {
      final generator = DungeonGenerator();
      final dungeon = generator.generate(-1);
      expect(dungeon.seed, 0x7fffffff);
      expect(dungeon.id, 'dungeon-7fffffff');
    });

    test('danger stays within supported range', () {
      final generator = DungeonGenerator();
      for (var seed = 0; seed < 500; seed++) {
        final dungeon = generator.generate(seed);
        expect(dungeon.danger, inInclusiveRange(1, 10));
      }
    });
  });

  group('DungeonForge', () {
    const forge = DungeonForge();
    final generator = DungeonGenerator();

    test('preserve marks a dungeon as preserved', () {
      final result = forge.preserve(generator.generate(1));
      expect(result.disposition, DungeonDisposition.preserved);
    });

    test('destroy marks a dungeon as destroyed', () {
      final result = forge.destroy(generator.generate(2));
      expect(result.disposition, DungeonDisposition.destroyed);
    });

    test('destroyed dungeon cannot be fused', () {
      final destroyed = forge.destroy(generator.generate(3));
      final other = generator.generate(4);
      expect(() => forge.fuse(destroyed, other), throwsStateError);
    });

    test('fusion records lineage and combines resources', () {
      final a = forge.preserve(generator.generate(5));
      final b = forge.preserve(generator.generate(6));
      final fused = forge.fuse(a, b);
      expect(fused.parentIds, [a.id, b.id]);
      expect(fused.resources.toSet(), containsAll(a.resources));
      expect(fused.resources.toSet(), containsAll(b.resources));
      expect(fused.danger, inInclusiveRange(1, 10));
    });

    test('same dungeon cannot fuse with itself', () {
      final dungeon = generator.generate(7);
      expect(() => forge.fuse(dungeon, dungeon), throwsArgumentError);
    });
  });
}
