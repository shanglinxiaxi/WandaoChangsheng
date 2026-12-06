import 'core_game_repository.dart';
import 'cultivation_repository.dart';
import 'cultivation_system.dart';
import 'game_inventory_repository.dart';
import 'character.dart';

class CultivationService {
  CultivationService({
    CoreGameRepository? characters,
    CultivationRepository? cultivation,
    GameInventoryRepository? inventory,
  }) : _characters = characters ?? CoreGameRepository(),
       _cultivation = cultivation ?? CultivationRepository(),
       _inventory = inventory ?? GameInventoryRepository();

  final CoreGameRepository _characters;
  final CultivationRepository _cultivation;
  final GameInventoryRepository _inventory;

  Future<PlayerCharacter?> processWorldDay({
    required PlayerCharacter player,
    required int day,
  }) async {
    var state = await _cultivation.load(player.id);
    if (state == null || !state.autoCultivation || state.lastPracticeDay >= day) {
      return null;
    }
    final elapsed = (day - state.lastPracticeDay).clamp(1, 365).toInt();
    final stones = await _inventory.quantity('spirit_stone');
    state = state.copyWith(
      energy: (state.energy + elapsed * 25).clamp(0, 100).toInt(),
      dailyExperience: 0,
      lastPracticeDay: day,
      spiritStones: stones,
    );
    if (state.energy < 20) {
      await _cultivation.save(player.id, state);
      return null;
    }

    final codeSum = player.id.codeUnits.fold<int>(0, (sum, value) => sum + value);
    final result = const CultivationEngine().practice(
      state,
      CultivationInput(
        day: day,
        hours: 4,
        constitution: player.effectiveAttributes.constitution,
        comprehension: player.effectiveAttributes.comprehension,
        environmentQuality: 20,
        insightRoll: (day * 97 + codeSum + state.insightCount * 31 +
            state.dailyExperience * 17 + (state.technique?.proficiency ?? 0) * 13) % 10000,
        experienceCount: player.level,
        realmDailyCap: 100,
      ),
    );
    final updatedPlayer = result.gainedExperience > 0
        ? player.gainExperience(result.gainedExperience)
        : player;
    if (result.gainedExperience > 0) {
      await _characters.saveCharacterAndCultivation(updatedPlayer, result.state);
    } else {
      await _cultivation.save(player.id, result.state);
    }
    return result.gainedExperience > 0 ? updatedPlayer : null;
  }
}
