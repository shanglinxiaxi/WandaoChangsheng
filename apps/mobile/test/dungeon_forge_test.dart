import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/dungeon.dart';
import 'package:wandao_changsheng/domain/dungeon_forge.dart';

void main() {
  const forge = DungeonForge();

  const alpha = Dungeon(
    id: 'world:alpha',
    name: '甲界',
    seed: 11,
    ecology: '甲',
    resources: ['木灵', '青苔'],
    danger: 2,
    disposition: DungeonDisposition.preserved,
  );
  const beta = Dungeon(
    id: 'world/beta',
    name: '乙界',
    seed: 22,
    ecology: '乙',
    resources: ['火晶', '青苔'],
    danger: 4,
    disposition: DungeonDisposition.preserved,
  );

  test('fusion identity and result do not depend on input order', () {
    final ab = forge.fuse(alpha, beta);
    final ba = forge.fuse(beta, alpha);
    expect(ab.id, ba.id);
    expect(ab.seed, ba.seed);
    expect(ab.parentIds, ba.parentIds);
    expect(ab.resources, ['木灵', '火晶', '青苔']);
    expect(ab.danger, 3);
    expect(ab.disposition, DungeonDisposition.preserved);
  });

  test('unpreserved worlds cannot be fused', () {
    const unexplored = Dungeon(
      id: 'not-preserved',
      name: '未保留之界',
      seed: 3,
      ecology: '荒界',
      resources: ['砂石'],
      danger: 1,
    );
    expect(() => forge.fuse(unexplored, alpha), throwsStateError);
  });

  test('the same world cannot be fused with itself', () {
    expect(() => forge.fuse(alpha, alpha), throwsArgumentError);
  });

  test('destroyed or consumed worlds cannot be reused', () {
    final destroyed = forge.destroy(alpha);
    expect(destroyed.disposition, DungeonDisposition.destroyed);
    expect(() => forge.preserve(destroyed), throwsStateError);
    final consumed = alpha.copyWith(disposition: DungeonDisposition.consumed);
    expect(() => forge.fuse(consumed, beta), throwsStateError);
  });
}
