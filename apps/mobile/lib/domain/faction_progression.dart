import 'faction.dart';

class FactionProgressionResult {
  const FactionProgressionResult({required this.faction, required this.score, required this.nextThreshold});
  final Faction faction;
  final int score;
  final int nextThreshold;
}

class FactionProgressionEngine {
  const FactionProgressionEngine();

  FactionProgressionResult evaluate(Faction faction) {
    final contribution = faction.members.values.fold<int>(
      0, (sum, member) => sum + member.contribution);
    final resourceValue = faction.resources.entries.fold<int>(0, (sum, entry) {
      final weight = switch (entry.key) {
        'spirit_stone' => 5,
        'herbs' => 3,
        'wood' || 'stone' => 2,
        _ => 1,
      };
      return sum + entry.value * weight;
    });
    final score = faction.reputation + contribution + resourceValue;
    var level = faction.level;
    while (score >= level * 100) {
      level++;
    }
    final updated = level == faction.level ? faction : faction.copyWith(level: level);
    return FactionProgressionResult(
      faction: updated,
      score: score,
      nextThreshold: level * 100,
    );
  }
}
