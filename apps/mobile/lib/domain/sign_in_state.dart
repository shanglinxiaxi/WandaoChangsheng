/// Versioned, serializable lifetime sign-in state.
class SignInState {
  const SignInState({
    this.schemaVersion = 1,
    this.totalDays = 0,
    this.lastSignInDate,
    this.claimedMilestoneIds = const <String>[],
    this.signInDateKeys = const <String>[],
  }) : assert(schemaVersion > 0),
       assert(totalDays >= 0);

  final int schemaVersion;
  final int totalDays;
  final String? lastSignInDate;
  final List<String> claimedMilestoneIds;
  final List<String> signInDateKeys;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'totalDays': totalDays,
    'lastSignInDate': lastSignInDate,
    'claimedMilestoneIds': claimedMilestoneIds,
    'signInDateKeys': signInDateKeys,
  };

  factory SignInState.fromJson(Map<String, Object?> json) {
    final rawDays = json['totalDays'];
    final days = rawDays is int && rawDays >= 0 ? rawDays : 0;
    final rawClaims = json['claimedMilestoneIds'];
    final rawDates = json['signInDateKeys'];
    return SignInState(
      schemaVersion: json['schemaVersion'] is int
          ? (json['schemaVersion'] as int).clamp(1, 1) : 1,
      totalDays: days,
      lastSignInDate: json['lastSignInDate'] is String
          ? json['lastSignInDate'] as String : null,
      claimedMilestoneIds: rawClaims is List
          ? rawClaims.whereType<String>().toSet().toList() : const [],
      signInDateKeys: rawDates is List
          ? rawDates.whereType<String>().toSet().toList() : const [],
    );
  }
}
