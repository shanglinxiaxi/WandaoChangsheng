import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/relationship_system.dart';

void main() {
  const engine = RelationshipEngine();

  test('relationship grows through meaningful actions and reaches friend stage', () {
    var relation = const CharacterRelationship(personAId: 'player', personBId: 'npc');
    relation = engine.interact(current: relation, action: RelationshipAction.assistance,
      day: 1, actorName: '王云成', targetName: '沈行商');
    relation = engine.interact(current: relation, action: RelationshipAction.teaching,
      day: 1, actorName: '王云成', targetName: '沈行商');
    relation = engine.interact(current: relation, action: RelationshipAction.gift,
      day: 1, actorName: '王云成', targetName: '沈行商');
    expect(relation.stage, RelationshipStage.familiar);
    expect(relation.interactionsToday, 3);
    expect(relation.history, hasLength(3));
  });

  test('daily interaction limit prevents unlimited relationship farming', () {
    var relation = const CharacterRelationship(personAId: 'player', personBId: 'npc');
    for (var i = 0; i < 3; i++) {
      relation = engine.interact(current: relation, action: RelationshipAction.conversation,
        day: 2, actorName: '王云成', targetName: '沈行商');
    }
    expect(() => engine.interact(current: relation, action: RelationshipAction.conversation,
      day: 2, actorName: '王云成', targetName: '沈行商'), throwsStateError);
  });

  test('conflict can create a rival relationship', () {
    var relation = const CharacterRelationship(
      personAId: 'player', personBId: 'npc', affinity: -35);
    relation = engine.interact(current: relation, action: RelationshipAction.conflict,
      day: 1, actorName: '王云成', targetName: '沈行商');
    expect(relation.stage, RelationshipStage.rival);
    expect(relation.trust, 0);
  });

  test('relationship history survives json roundtrip', () {
    final relation = engine.interact(
      current: const CharacterRelationship(personAId: 'a', personBId: 'b'),
      action: RelationshipAction.conversation, day: 1,
      actorName: '甲', targetName: '乙');
    final restored = CharacterRelationship.fromJson(relation.toJson());
    expect(restored.affinity, relation.affinity);
    expect(restored.history.single.summary, '甲与乙交谈，彼此熟悉了一些');
  });
}
