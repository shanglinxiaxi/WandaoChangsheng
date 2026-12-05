/// Compact, versioned lifetime sign-in state.
///
/// Only the last successful date is required to prevent same-day duplicates;
/// storing every historical date would make the save grow without a bound.
class SignInState {
  const SignInState({
    this.schemaVersion = 1,
    this.totalDays = 0,
    this.lastSignInDate,
    this.claimedMilestoneIds = const <String>[],
  }) : assert(schemaVersion > 0),
       assert(totalDays >= 0);

  final int schemaVersion;
  final int totalDays;
  final String? lastSignInDate;
  final List<String> claimedMilestoneIds;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'totalDays': totalDays,
    'lastSignInDate': lastSignInDate,
    'claimedMilestoneIds': claimedMilestoneIds,
  };

  factory SignInState.fromJson(Map<String, Object?> json) {
    final rawDays = json['totalDays'];
    final days = rawDays is int && rawDays >= 0 ? rawDays : 0;
    final rawClaims = json['claimedMilestoneIds'];
    final rawVersion = json['schemaVersion'];
    return SignInState(
      // Unknown future schemas are read conservatively as the current schema.
      schemaVersion: rawVersion == 1 ? 1 : 1,
      totalDays: days,
      lastSignInDate: json['lastSignInDate'] is String
          ? json['lastSignInDate'] as String : null,
      claimedMilestoneIds: rawClaims is List
          ? rawClaims.whereType<String>().toSet().toList() : const [],
    );
  }
}
