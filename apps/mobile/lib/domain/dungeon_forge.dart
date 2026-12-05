import 'dungeon.dart';

class DungeonForge {
  const DungeonForge();

  Dungeon preserve(Dungeon dungeon) {
    _ensureAvailable(dungeon);
    return dungeon.copyWith(disposition: DungeonDisposition.preserved);
  }

  Dungeon destroy(Dungeon dungeon) {
    _ensureAvailable(dungeon);
    return dungeon.copyWith(disposition: DungeonDisposition.destroyed);
  }

  Dungeon fuse(Dungeon a, Dungeon b) {
    _ensureAvailable(a);
    _ensureAvailable(b);
    if (a.id == b.id) {
      throw ArgumentError('不能将同一个秘境与自身融合');
    }
    final combined = <String>{...a.resources, ...b.resources}.toList()..sort();
    final seed = ((a.seed * 31) ^ b.seed) & 0x7fffffff;
    return Dungeon(
      id: 'fusion-${seed.toRadixString(16)}',
      name: '${a.ecology}×${b.ecology}·融合界',
      seed: seed,
      ecology: '${a.ecology}与${b.ecology}共生',
      resources: combined,
      danger: ((a.danger + b.danger + 1) / 2).ceil().clamp(1, 10).toInt(),
      parentIds: [a.id, b.id],
    );
  }

  void _ensureAvailable(Dungeon dungeon) {
    if (dungeon.disposition == DungeonDisposition.destroyed ||
        dungeon.disposition == DungeonDisposition.consumed) {
      throw StateError('该秘境已不可操作');
    }
  }
}
