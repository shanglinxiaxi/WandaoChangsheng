enum BattleTactic { assault, defense, flanking, ambush, formation }

enum BattleOutcome { victory, defeat, draw }

extension BattleTacticChinese on BattleTactic {
  String get chineseName => switch (this) {
    BattleTactic.assault => '强攻',
    BattleTactic.defense => '固守',
    BattleTactic.flanking => '侧翼迂回',
    BattleTactic.ambush => '伏击',
    BattleTactic.formation => '阵法推进',
  };
}

class BattleUnit {
  const BattleUnit({
    required this.name,
    required this.attack,
    required this.defense,
    required this.health,
    required this.speed,
    this.morale = 100,
  });

  final String name;
  final int attack;
  final int defense;
  final int health;
  final int speed;
  final int morale;

  BattleUnit copyWith({int? health, int? morale}) => BattleUnit(
        name: name,
        attack: attack,
        defense: defense,
        health: health ?? this.health,
        speed: speed,
        morale: morale ?? this.morale,
      );
}

class BattleSide {
  const BattleSide({
    required this.name,
    required this.units,
    required this.tactic,
  });

  final String name;
  final List<BattleUnit> units;
  final BattleTactic tactic;

  int get totalHealth => units.fold(0, (sum, unit) => sum + unit.health);
  int get totalAttack => units.fold(0, (sum, unit) => sum + unit.attack);
  int get livingUnits => units.where((unit) => unit.health > 0).length;
}

class BattleLogEntry {
  const BattleLogEntry({
    required this.round,
    required this.actor,
    required this.description,
    required this.damage,
  });

  final int round;
  final String actor;
  final String description;
  final int damage;
}

class BattleResult {
  const BattleResult({
    required this.seed,
    required this.stage,
    required this.outcome,
    required this.rounds,
    required this.playerRemainingHealth,
    required this.enemyRemainingHealth,
    required this.reward,
    required this.log,
    required this.enemyTactic,
  });

  final int seed;
  final int stage;
  final BattleOutcome outcome;
  final int rounds;
  final int playerRemainingHealth;
  final int enemyRemainingHealth;
  final int reward;
  final List<BattleLogEntry> log;
  final BattleTactic enemyTactic;
}

class BattleArena {
  const BattleArena();

  BattleResult resolve({
    required int seed,
    required int stage,
    required BattleSide player,
  }) {
    if (stage < 1) throw ArgumentError.value(stage, 'stage', '必须大于零');
    if (player.units.isEmpty || player.units.any((unit) =>
        unit.attack < 0 ||
        unit.defense < 0 ||
        unit.health <= 0 ||
        unit.speed < 0 ||
        unit.morale < 0 ||
        unit.morale > 100)) {
      throw ArgumentError('参战单位属性无效');
    }

    final random = _BattleRandom(seed);
    final enemyTactic = _counterTactic(player.tactic, random);
    final enemy = _enemyFor(stage, enemyTactic);
    var playerUnits = player.units.map((unit) => unit.copyWith()).toList();
    var enemyUnits = enemy.units.map((unit) => unit.copyWith()).toList();
    final log = <BattleLogEntry>[];
    var round = 0;

    while (_living(playerUnits) && _living(enemyUnits) && round < 20) {
      round++;
      final playerPower = _tacticModifier(player.tactic, enemyTactic);
      final enemyPower = _tacticModifier(enemyTactic, player.tactic);
      final playerDamage = _strike(playerUnits, enemyUnits, playerPower, random);
      enemyUnits = playerDamage.units;
      if (playerDamage.damage > 0) {
        log.add(BattleLogEntry(
          round: round,
          actor: player.name,
          description: '我方采用${player.tactic.chineseName}，集中力量发动攻势，造成${playerDamage.damage}点伤害。',
          damage: playerDamage.damage,
        ));
      }

      if (_living(enemyUnits)) {
        final enemyDamage = _strike(enemyUnits, playerUnits, enemyPower, random);
        playerUnits = enemyDamage.units;
        if (enemyDamage.damage > 0) {
          log.add(BattleLogEntry(
            round: round,
            actor: enemy.name,
            description: '敌方采用${enemyTactic.chineseName}，组织反击，造成${enemyDamage.damage}点伤害。',
            damage: enemyDamage.damage,
          ));
        }
      }
    }

    final playerHealth = _health(playerUnits);
    final enemyHealth = _health(enemyUnits);
    final outcome = playerHealth > 0 && enemyHealth == 0
        ? BattleOutcome.victory
        : enemyHealth > 0 && playerHealth == 0
            ? BattleOutcome.defeat
            : BattleOutcome.draw;
    final reward = outcome == BattleOutcome.victory
        ? _rewardFor(stage, playerHealth, player.units)
        : 0;

    return BattleResult(
      seed: seed,
      stage: stage,
      outcome: outcome,
      rounds: round,
      playerRemainingHealth: playerHealth,
      enemyRemainingHealth: enemyHealth,
      reward: reward,
      log: List.unmodifiable(log),
      enemyTactic: enemyTactic,
    );
  }

  BattleSide _enemyFor(int stage, BattleTactic tactic) {
    final scale = 1 + (stage - 1) ~/ 3;
    return BattleSide(
      name: '第$stage重守关军',
      tactic: tactic,
      units: [
        BattleUnit(name: '前锋', attack: 9 * scale, defense: 4 * scale,
            health: 42 * scale, speed: 7 + scale),
        BattleUnit(name: '中军', attack: 7 * scale, defense: 7 * scale,
            health: 54 * scale, speed: 5 + scale),
        BattleUnit(name: '后军', attack: 8 * scale, defense: 3 * scale,
            health: 36 * scale, speed: 6 + scale),
      ],
    );
  }

  BattleTactic _counterTactic(BattleTactic tactic, _BattleRandom random) {
    switch (tactic) {
      case BattleTactic.assault:
        return random.nextInt(100) < 75
            ? BattleTactic.defense
            : BattleTactic.flanking;
      case BattleTactic.defense:
        return random.nextInt(100) < 75
            ? BattleTactic.flanking
            : BattleTactic.ambush;
      case BattleTactic.flanking:
        return random.nextInt(100) < 75
            ? BattleTactic.ambush
            : BattleTactic.formation;
      case BattleTactic.ambush:
        return random.nextInt(100) < 75
            ? BattleTactic.formation
            : BattleTactic.assault;
      case BattleTactic.formation:
        return random.nextInt(100) < 75
            ? BattleTactic.assault
            : BattleTactic.defense;
    }
  }

  int _tacticModifier(BattleTactic own, BattleTactic opponent) {
    if ((own == BattleTactic.assault && opponent == BattleTactic.ambush) ||
        (own == BattleTactic.defense && opponent == BattleTactic.assault) ||
        (own == BattleTactic.flanking && opponent == BattleTactic.defense) ||
        (own == BattleTactic.ambush && opponent == BattleTactic.formation) ||
        (own == BattleTactic.formation && opponent == BattleTactic.flanking)) {
      return 115;
    }
    return 100;
  }

  _StrikeResult _strike(
    List<BattleUnit> attackers,
    List<BattleUnit> defenders,
    int modifier,
    _BattleRandom random,
  ) {
    final aliveAttackers = attackers.where((unit) => unit.health > 0).toList()
      ..sort((a, b) => b.speed.compareTo(a.speed));
    if (aliveAttackers.isEmpty || defenders.every((unit) => unit.health <= 0)) {
      return _StrikeResult(defenders, 0);
    }
    final updated = defenders.toList();
    var totalDamage = 0;
    for (final attacker in aliveAttackers) {
      final liveIndices = <int>[
        for (var i = 0; i < updated.length; i++)
          if (updated[i].health > 0) i,
      ]..sort((a, b) => updated[a].health.compareTo(updated[b].health));
      if (liveIndices.isEmpty) break;
      final targetIndex = liveIndices.first;
      final target = updated[targetIndex];
      final moraleFactor = 75 + attacker.morale ~/ 4;
      final raw = attacker.attack + random.nextInt(5) - target.defense ~/ 2;
      final damage = ((raw < 1 ? 1 : raw) * modifier * moraleFactor ~/ 10000)
          .clamp(1, 9999).toInt();
      final remaining = (target.health - damage).clamp(0, target.health).toInt();
      updated[targetIndex] = target.copyWith(
        health: remaining,
        morale: (target.morale - 5).clamp(0, 100).toInt(),
      );
      totalDamage += target.health - remaining;
      if (remaining == 0) break;
    }
    return _StrikeResult(updated, totalDamage);
  }

  int _rewardFor(int stage, int remaining, List<BattleUnit> original) {
    final total = original.fold(0, (sum, unit) => sum + unit.health);
    final survival = total == 0 ? 0 : remaining * 100 ~/ total;
    final base = 10 + stage * 5;
    final multiplier = 50 + survival ~/ 2;
    return (base * multiplier ~/ 100).clamp(1, 1000).toInt();
  }

  bool _living(List<BattleUnit> units) => units.any((unit) => unit.health > 0);
  int _health(List<BattleUnit> units) =>
      units.fold(0, (sum, unit) => sum + (unit.health > 0 ? unit.health : 0));
}

class _StrikeResult {
  const _StrikeResult(this.units, this.damage);
  final List<BattleUnit> units;
  final int damage;
}

class _BattleRandom {
  _BattleRandom(int seed) : _state = seed & 0x7fffffff;
  int _state;

  int nextInt(int max) {
    _state = (1103515245 * _state + 12345) & 0x7fffffff;
    return _state % max;
  }
}
