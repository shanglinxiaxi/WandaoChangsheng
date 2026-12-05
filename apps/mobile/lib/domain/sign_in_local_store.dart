import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_milestone.dart';
import 'sign_in_reward_catalog.dart';
import 'sign_in_service.dart';
import 'sign_in_state.dart';

class SignInSnapshot {
  const SignInSnapshot({required this.state, required this.inventory});

  final SignInState state;
  final Map<String, int> inventory;
}

/// Offline persistence using one serialized snapshot key. Sign-in claims and
/// reward inventory are encoded together and committed by one setString call,
/// preventing the app from recording a claim without its matching inventory
/// update. This is local consistency, not protection against save-file edits.
class SignInLocalStore {
  SignInLocalStore({SharedPreferencesAsync? preferences})
      : _preferences = preferences ?? SharedPreferencesAsync();

  static const _storageKey = 'wandao.sign_in.snapshot.v1';
  final SharedPreferencesAsync _preferences;
  final _service = const SignInService();

  Future<SignInSnapshot> load() async {
    final raw = await _preferences.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return const SignInSnapshot(state: SignInState(), inventory: {});
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const SignInSnapshot(state: SignInState(), inventory: {});
      }
      final stateJson = decoded['state'];
      final inventoryJson = decoded['inventory'];
      final inventory = <String, int>{};
      if (inventoryJson is Map) {
        for (final entry in inventoryJson.entries) {
          if (entry.key is String && entry.value is int &&
              (entry.value as int) >= 0) {
            inventory[entry.key as String] = entry.value as int;
          }
        }
      }
      return SignInSnapshot(
        state: stateJson is Map<String, dynamic>
            ? SignInState.fromJson(stateJson)
            : const SignInState(),
        inventory: inventory,
      );
    } on FormatException {
      return const SignInSnapshot(state: SignInState(), inventory: {});
    }
  }

  Future<SignInOutcome> signIn(DateTime now) async {
    final current = await load();
    final outcome = _service.signIn(current.state, now);
    if (outcome.result == SignInResult.success) {
      await _write(SignInSnapshot(
        state: outcome.state,
        inventory: current.inventory,
      ));
    }
    return outcome;
  }

  Future<SignInMilestone?> claim(String milestoneId) async {
    final current = await load();
    final claim = _service.claimMilestone(current.state, milestoneId);
    final milestone = claim.milestone;
    if (milestone == null) return null;

    final nextInventory = Map<String, int>.from(current.inventory);
    nextInventory[milestone.rewardKey] =
        (nextInventory[milestone.rewardKey] ?? 0) + milestone.quantity;

    // Both changes are serialized into one snapshot before the single write.
    await _write(SignInSnapshot(
      state: claim.state,
      inventory: nextInventory,
    ));
    return milestone;
  }

  Future<void> _write(SignInSnapshot snapshot) async {
    final payload = jsonEncode({
      'schemaVersion': 1,
      'state': snapshot.state.toJson(),
      'inventory': snapshot.inventory,
    });
    final saved = await _preferences.setString(_storageKey, payload);
    if (!saved) {
      throw StateError('Unable to persist sign-in snapshot');
    }
  }
}
