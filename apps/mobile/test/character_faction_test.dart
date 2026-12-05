import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/faction.dart';

void main() {
  group('PlayerCharacter', () {
    test('experience can cross multiple levels and awards attribute points', () {
      final character = PlayerCharacter(id: 'p1', name: '行者')
          .gainExperience(350);
      expect(character.level, 3);
      expect(character.experience, 50);
      expect(character.unspentAttributePoints, 10);
    });

    test('attribute allocation is bounded by available points', () {
      final character = PlayerCharacter(
        id: 'p1',
        name: '行者',
        unspentAttributePoints: 3,
      ).allocateAttribute('attack', points: 2);
      expect(character.baseAttributes.attack, 7);
      expect(character.unspentAttributePoints, 1);
      expect(() => character.allocateAttribute('unknown'), throwsArgumentError);
    });

    test('character data round trips through JSON', () {
      final character = PlayerCharacter(
        id: 'p2',
        name: '观星者',
        path: CharacterPath.arcane,
        factionId: 'f1',
      );
      final restored = PlayerCharacter.fromJson(character.toJson());
      expect(restored.id, character.id);
      expect(restored.path, CharacterPath.arcane);
      expect(restored.factionId, 'f1');
    });
  });

  group('Faction', () {
    Faction createFaction() => Faction(
          id: 'f1',
          name: '青云宗',
          type: FactionType.sect,
          members: {
            'p1': const FactionMember(
              characterId: 'p1',
              rank: FactionRank.leader,
            ),
          },
        );

    test('membership, contribution and resource ledger stay consistent', () {
      final faction = createFaction()
          .join('p2', day: 12)
          .contribute('p2', 30)
          .changeResource('spirit_stone', 50);
      expect(faction.members['p2']!.contribution, 30);
      expect(faction.resources['spirit_stone'], 50);
      expect(() => faction.changeResource('spirit_stone', -60), throwsStateError);
    });

    test('leadership transfer preserves exactly one leader', () {
      final faction = createFaction()
          .join('p2')
          .transferLeadership('p2');
      expect(faction.leaderId, 'p2');
      expect(
        faction.members.values.where((m) => m.rank == FactionRank.leader).length,
        1,
      );
      expect(() => faction.leave('p2'), throwsStateError);
    });

    test('faction data round trips through JSON', () {
      final faction = createFaction().join('p2').changeResource('food', 12);
      final restored = Faction.fromJson(faction.toJson());
      expect(restored.name, faction.name);
      expect(restored.members.length, 2);
      expect(restored.resources['food'], 12);
    });
  });
}
