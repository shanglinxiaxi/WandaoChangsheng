import 'dart:convert';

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
    if (a.disposition != DungeonDisposition.preserved ||
        b.disposition != DungeonDisposition.preserved) {
      throw StateError('只有已保留的秘境才能融合');
    }

    final parents = [a.id, b.id]..sort();
    final parentA = parents[0];
    final parentB = parents[1];
    final encodedA = base64Url.encode(utf8.encode(parentA));
    final encodedB = base64Url.encode(utf8.encode(parentB));
    final stableKey = '$parentA\u0000$parentB';
    final seed = _stableSeed(stableKey);
    final first = a.id == parentA ? a : b;
    final second = a.id == parentA ? b : a;
    final combined = <String>{...a.resources, ...b.resources}.toList()..sort();

    return Dungeon(
      id: 'fusion-$encodedA.$encodedB',
      name: '${first.ecology}×${second.ecology}·融合界',
      seed: seed,
      ecology: '${first.ecology}与${second.ecology}共生',
      resources: combined,
      danger: ((a.danger + b.danger + 1) ~/ 2).clamp(1, 10),
      disposition: DungeonDisposition.preserved,
      parentIds: parents,
    );
  }

  int _stableSeed(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  void _ensureAvailable(Dungeon dungeon) {
    if (dungeon.disposition == DungeonDisposition.destroyed ||
        dungeon.disposition == DungeonDisposition.consumed) {
      throw StateError('该秘境已不可操作');
    }
  }
}
