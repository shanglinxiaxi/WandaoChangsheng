enum FactionType { sect, clan, nation, guild, alliance, civilization }
enum FactionRank { member, elite, elder, deputyLeader, leader }

class FactionMember {
  const FactionMember({
    required this.characterId,
    this.rank = FactionRank.member,
    this.contribution = 0,
    this.joinedAtDay = 0,
  })  : assert(characterId != ''),
        assert(contribution >= 0),
        assert(joinedAtDay >= 0);

  final String characterId;
  final FactionRank rank;
  final int contribution;
  final int joinedAtDay;

  FactionMember copyWith({
    FactionRank? rank,
    int? contribution,
  }) =>
      FactionMember(
        characterId: characterId,
        rank: rank ?? this.rank,
        contribution: contribution ?? this.contribution,
        joinedAtDay: joinedAtDay,
      );

  Map<String, Object> toJson() => {
        'characterId': characterId,
        'rank': rank.name,
        'contribution': contribution,
        'joinedAtDay': joinedAtDay,
      };

  factory FactionMember.fromJson(Map<String, Object?> json) => FactionMember(
        characterId: json['characterId']! as String,
        rank: FactionRank.values.firstWhere(
          (value) => value.name == json['rank'],
          orElse: () => FactionRank.member,
        ),
        contribution: json['contribution'] as int? ?? 0,
        joinedAtDay: json['joinedAtDay'] as int? ?? 0,
      );
}

class Faction {
  Faction({
    required this.id,
    required this.name,
    required this.type,
    required Map<String, FactionMember> members,
    this.level = 1,
    Map<String, int> resources = const {},
    this.reputation = 0,
    this.foundedAtDay = 0,
  })  : assert(id != ''),
        assert(name != ''),
        assert(level > 0),
        assert(reputation >= 0),
        members = Map.unmodifiable(members),
        resources = Map.unmodifiable(resources) {
    if (members.values.where((member) => member.rank == FactionRank.leader).length != 1) {
      throw ArgumentError('势力必须且只能有一名领袖');
    }
    if (members.keys.any((id) => id != members[id]!.characterId)) {
      throw ArgumentError('成员索引与人物编号不一致');
    }
    if (resources.values.any((amount) => amount < 0)) {
      throw ArgumentError('势力资源不能为负数');
    }
  }

  final String id;
  final String name;
  final FactionType type;
  final int level;
  final Map<String, FactionMember> members;
  final Map<String, int> resources;
  final int reputation;
  final int foundedAtDay;

  String get leaderId => members.values
      .singleWhere((member) => member.rank == FactionRank.leader)
      .characterId;

  Faction join(String characterId, {int day = 0}) {
    if (members.containsKey(characterId)) {
      throw StateError('人物已经是该势力成员');
    }
    final next = Map<String, FactionMember>.from(members)
      ..[characterId] = FactionMember(
        characterId: characterId,
        joinedAtDay: day,
      );
    return copyWith(members: next);
  }

  Faction leave(String characterId) {
    final member = members[characterId];
    if (member == null) throw StateError('人物不是该势力成员');
    if (member.rank == FactionRank.leader) {
      throw StateError('领袖必须先移交职位，不能直接离开');
    }
    final next = Map<String, FactionMember>.from(members)..remove(characterId);
    return copyWith(members: next);
  }

  Faction promote(String characterId, FactionRank rank) {
    if (!members.containsKey(characterId)) throw StateError('人物不是该势力成员');
    if (rank == FactionRank.leader && characterId != leaderId) {
      throw StateError('领袖职位必须通过正式移交流程变更');
    }
    final next = Map<String, FactionMember>.from(members);
    next[characterId] = next[characterId]!.copyWith(rank: rank);
    return copyWith(members: next);
  }

  Faction transferLeadership(String newLeaderId) {
    if (!members.containsKey(newLeaderId)) {
      throw StateError('新领袖必须是现有成员');
    }
    if (newLeaderId == leaderId) return this;
    final next = Map<String, FactionMember>.from(members);
    next[leaderId] = next[leaderId]!.copyWith(rank: FactionRank.elder);
    next[newLeaderId] = next[newLeaderId]!.copyWith(rank: FactionRank.leader);
    return copyWith(members: next);
  }

  Faction contribute(String characterId, int amount) {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount');
    final member = members[characterId];
    if (member == null) throw StateError('只有势力成员可以贡献');
    final nextMembers = Map<String, FactionMember>.from(members)
      ..[characterId] = member.copyWith(
        contribution: member.contribution + amount,
      );
    return copyWith(members: nextMembers);
  }

  Faction changeResource(String resourceId, int delta) {
    if (resourceId.isEmpty || delta == 0) {
      throw ArgumentError('资源编号不能为空，变动不能为零');
    }
    final nextResources = Map<String, int>.from(resources);
    final nextAmount = (nextResources[resourceId] ?? 0) + delta;
    if (nextAmount < 0) throw StateError('势力资源不足');
    nextResources[resourceId] = nextAmount;
    return copyWith(resources: nextResources);
  }

  Faction copyWith({
    String? name,
    FactionType? type,
    int? level,
    Map<String, FactionMember>? members,
    Map<String, int>? resources,
    int? reputation,
  }) =>
      Faction(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        level: level ?? this.level,
        members: members ?? this.members,
        resources: resources ?? this.resources,
        reputation: reputation ?? this.reputation,
        foundedAtDay: foundedAtDay,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'level': level,
        'members': members.map((key, value) => MapEntry(key, value.toJson())),
        'resources': resources,
        'reputation': reputation,
        'foundedAtDay': foundedAtDay,
      };

  factory Faction.fromJson(Map<String, Object?> json) {
    final rawMembers = Map<String, Object?>.from(json['members'] as Map? ?? {});
    final rawResources = Map<String, Object?>.from(json['resources'] as Map? ?? {});
    final members = rawMembers.map((key, value) => MapEntry(
          key,
          FactionMember.fromJson(Map<String, Object?>.from(value as Map)),
        ));
    return Faction(
      id: json['id']! as String,
      name: json['name']! as String,
      type: FactionType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => FactionType.sect,
      ),
      level: json['level'] as int? ?? 1,
      members: members,
      resources: rawResources.map((key, value) => MapEntry(key, value as int)),
      reputation: json['reputation'] as int? ?? 0,
      foundedAtDay: json['foundedAtDay'] as int? ?? 0,
    );
  }
}
