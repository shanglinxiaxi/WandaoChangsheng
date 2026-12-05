class BattleRewardQuote {
  const BattleRewardQuote({
    required this.baseReward,
    required this.finalReward,
    required this.attemptNumber,
    required this.multiplierPercent,
    required this.exemptionApplied,
  });

  final int baseReward;
  final int finalReward;
  final int attemptNumber;
  final int multiplierPercent;
  final bool exemptionApplied;
}

/// Tracks repeat attempts independently for each challenge stage.
/// The fifth, tenth, fifteenth... victory attempt receives a one-time
/// full-reward exemption for that stage.
class BattleRewardLedger {
  BattleRewardLedger({
    this.exemptionInterval = 5,
    this.minimumMultiplierPercent = 20,
  }) {
    if (exemptionInterval < 2) {
      throw ArgumentError.value(exemptionInterval, 'exemptionInterval');
    }
    if (minimumMultiplierPercent < 1 || minimumMultiplierPercent > 100) {
      throw ArgumentError.value(minimumMultiplierPercent, 'minimumMultiplierPercent');
    }
  }

  final int exemptionInterval;
  final int minimumMultiplierPercent;
  final Map<int, int> _victoryAttemptsByStage = {};

  int victoriesAt(int stage) => _victoryAttemptsByStage[stage] ?? 0;

  BattleRewardQuote recordVictory({
    required int stage,
    required int baseReward,
  }) {
    if (stage < 1) throw ArgumentError.value(stage, 'stage');
    if (baseReward < 0) throw ArgumentError.value(baseReward, 'baseReward');

    final attempt = victoriesAt(stage) + 1;
    _victoryAttemptsByStage[stage] = attempt;

    final exemption = attempt % exemptionInterval == 0;
    final multiplier = exemption ? 100 : _multiplierFor(attempt);
    final reward = baseReward * multiplier ~/ 100;

    return BattleRewardQuote(
      baseReward: baseReward,
      finalReward: reward,
      attemptNumber: attempt,
      multiplierPercent: multiplier,
      exemptionApplied: exemption,
    );
  }

  int _multiplierFor(int attempt) {
    if (attempt <= 1) return 100;
    if (attempt == 2) return 60;
    if (attempt == 3) return 40;
    if (attempt == 4) return 30;
    return minimumMultiplierPercent;
  }

  Map<int, int> exportState() => Map.unmodifiable(_victoryAttemptsByStage);

  void restoreState(Map<int, int> state) {
    if (state.entries.any((entry) => entry.key < 1 || entry.value < 0)) {
      throw ArgumentError('奖励记录数据无效');
    }
    _victoryAttemptsByStage
      ..clear()
      ..addAll(state);
  }
}
