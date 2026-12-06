enum RelationshipStage { stranger, acquaintance, familiar, friend, confidant, rival }
enum RelationshipAction { conversation, sparring, gift, teaching, assistance, conflict }

class RelationshipEvent {
  const RelationshipEvent({
    required this.day,
    required this.action,
    required this.affinityDelta,
    required this.trustDelta,
    required this.summary,
  });
  final int day;
  final RelationshipAction action;
  final int affinityDelta;
  final int trustDelta;
  final String summary;

  Map<String, Object?> toJson() => {
    'day': day, 'action': action.name, 'affinityDelta': affinityDelta,
    'trustDelta': trustDelta, 'summary': summary,
  };

  factory RelationshipEvent.fromJson(Map<String, dynamic> json) => RelationshipEvent(
    day: json['day'] as int,
    action: RelationshipAction.values.firstWhere((x) => x.name == json['action']),
    affinityDelta: json['affinityDelta'] as int,
    trustDelta: json['trustDelta'] as int,
    summary: json['summary'] as String,
  );
}

class CharacterRelationship {
  const CharacterRelationship({
    required this.personAId,
    required this.personBId,
    this.affinity = 0,
    this.trust = 0,
    this.familiarity = 0,
    this.stage = RelationshipStage.stranger,
    this.lastInteractionDay = 0,
    this.interactionsToday = 0,
    this.history = const [],
  }) : assert(personAId != ''), assert(personBId != ''), assert(personAId != personBId),
       assert(affinity >= -100 && affinity <= 100),
       assert(trust >= 0 && trust <= 100),
       assert(familiarity >= 0 && familiarity <= 100),
       assert(interactionsToday >= 0);

  final String personAId;
  final String personBId;
  final int affinity;
  final int trust;
  final int familiarity;
  final RelationshipStage stage;
  final int lastInteractionDay;
  final int interactionsToday;
  final List<RelationshipEvent> history;

  String get key {
    final ids = [personAId, personBId]..sort();
    return ids.join('|');
  }

  Map<String, Object?> toJson() => {
    'personAId': personAId, 'personBId': personBId,
    'affinity': affinity, 'trust': trust, 'familiarity': familiarity,
    'stage': stage.name, 'lastInteractionDay': lastInteractionDay,
    'interactionsToday': interactionsToday,
    'history': history.map((item) => item.toJson()).toList(),
  };

  factory CharacterRelationship.fromJson(Map<String, dynamic> json) => CharacterRelationship(
    personAId: json['personAId'] as String,
    personBId: json['personBId'] as String,
    affinity: json['affinity'] as int? ?? 0,
    trust: json['trust'] as int? ?? 0,
    familiarity: json['familiarity'] as int? ?? 0,
    stage: RelationshipStage.values.firstWhere(
      (x) => x.name == json['stage'], orElse: () => RelationshipStage.stranger),
    lastInteractionDay: json['lastInteractionDay'] as int? ?? 0,
    interactionsToday: json['interactionsToday'] as int? ?? 0,
    history: (json['history'] as List? ?? const [])
      .map((x) => RelationshipEvent.fromJson(x as Map<String, dynamic>)).toList(),
  );
}

class RelationshipEngine {
  const RelationshipEngine();
  static const maxInteractionsPerDay = 3;

  CharacterRelationship interact({
    required CharacterRelationship current,
    required RelationshipAction action,
    required int day,
    required String actorName,
    required String targetName,
  }) {
    if (day < current.lastInteractionDay) throw StateError('纪年不能倒退，关系行动未结算');
    final count = day == current.lastInteractionDay ? current.interactionsToday : 0;
    if (count >= maxInteractionsPerDay) throw StateError('今日互动次数已用尽，请等待世界时间推进');
    final values = switch (action) {
      RelationshipAction.conversation => (2, 1, 4, '与$targetName交谈，彼此熟悉了一些'),
      RelationshipAction.sparring => (1, 2, 5, '与$targetName切磋，增进了了解'),
      RelationshipAction.gift => (3, 2, 2, '向$targetName赠礼，表达善意'),
      RelationshipAction.teaching => (4, 3, 5, '向$targetName传授心得'),
      RelationshipAction.assistance => (5, 4, 6, '帮助$targetName解决难题'),
      RelationshipAction.conflict => (-8, -5, 2, '与$targetName发生冲突，关系受到影响'),
    };
    final affinity = (current.affinity + values.$1).clamp(-100, 100).toInt();
    final trust = (current.trust + values.$2).clamp(0, 100).toInt();
    final familiarity = (current.familiarity + values.$3).clamp(0, 100).toInt();
    final stage = affinity <= -40 ? RelationshipStage.rival
      : affinity >= 80 && trust >= 70 ? RelationshipStage.confidant
      : affinity >= 50 && trust >= 35 ? RelationshipStage.friend
      : affinity >= 10 ? RelationshipStage.familiar
      : familiarity > 0 ? RelationshipStage.acquaintance
      : RelationshipStage.stranger;
    final event = RelationshipEvent(
      day: day, action: action, affinityDelta: values.$1,
      trustDelta: values.$2, summary: '$actorName${values.$4}',
    );
    return CharacterRelationship(
      personAId: current.personAId,
      personBId: current.personBId,
      affinity: affinity,
      trust: trust,
      familiarity: familiarity,
      stage: stage,
      lastInteractionDay: day,
      interactionsToday: count + 1,
      history: [...current.history, event],
    );
  }

  String stageName(RelationshipStage stage) => switch (stage) {
    RelationshipStage.stranger => '陌生',
    RelationshipStage.acquaintance => '相识',
    RelationshipStage.familiar => '熟识',
    RelationshipStage.friend => '好友',
    RelationshipStage.confidant => '知己',
    RelationshipStage.rival => '宿敌',
  };

  String actionName(RelationshipAction action) => switch (action) {
    RelationshipAction.conversation => '交谈',
    RelationshipAction.sparring => '切磋',
    RelationshipAction.gift => '赠礼',
    RelationshipAction.teaching => '授业',
    RelationshipAction.assistance => '协助',
    RelationshipAction.conflict => '冲突',
  };
}
