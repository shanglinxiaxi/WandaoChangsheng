enum CharacterPath { cultivation, martial, arcane, technology, nature, mixed }

class CharacterAttributes {
  const CharacterAttributes({
    this.vitality = 10,
    this.spirit = 10,
    this.attack = 5,
    this.defense = 5,
    this.speed = 5,
    this.comprehension = 5,
    this.constitution = 5,
  })  : assert(vitality >= 0),
        assert(spirit >= 0),
        assert(attack >= 0),
        assert(defense >= 0),
        assert(speed >= 0),
        assert(comprehension >= 0),
        assert(constitution >= 0);

  final int vitality;
  final int spirit;
  final int attack;
  final int defense;
  final int speed;
  final int comprehension;
  final int constitution;

  CharacterAttributes operator +(CharacterAttributes other) =>
      CharacterAttributes(
        vitality: vitality + other.vitality,
        spirit: spirit + other.spirit,
        attack: attack + other.attack,
        defense: defense + other.defense,
        speed: speed + other.speed,
        comprehension: comprehension + other.comprehension,
        constitution: constitution + other.constitution,
      );

  Map<String, Object> toJson() => {
        'vitality': vitality,
        'spirit': spirit,
        'attack': attack,
        'defense': defense,
        'speed': speed,
        'comprehension': comprehension,
        'constitution': constitution,
      };

  factory CharacterAttributes.fromJson(Map<String, Object?> json) =>
      CharacterAttributes(
        vitality: json['vitality'] as int? ?? 10,
        spirit: json['spirit'] as int? ?? 10,
        attack: json['attack'] as int? ?? 5,
        defense: json['defense'] as int? ?? 5,
        speed: json['speed'] as int? ?? 5,
        comprehension: json['comprehension'] as int? ?? 5,
        constitution: json['constitution'] as int? ?? 5,
      );
}

class PlayerCharacter {
  const PlayerCharacter({
    required this.id,
    required this.name,
    this.level = 1,
    this.experience = 0,
    this.unspentAttributePoints = 0,
    this.baseAttributes = const CharacterAttributes(),
    this.equipmentBonuses = const CharacterAttributes(
      vitality: 0,
      spirit: 0,
      attack: 0,
      defense: 0,
      speed: 0,
      comprehension: 0,
      constitution: 0,
    ),
    this.path = CharacterPath.cultivation,
    this.realm = '凡人',
    this.title = '初入尘世',
    this.factionId,
    this.birthDay = -6479,
  })  : assert(id != ''),
        assert(name != ''),
        assert(level > 0),
        assert(experience >= 0),
        assert(unspentAttributePoints >= 0);

  final String id;
  final String name;
  final int level;
  final int experience;
  final int unspentAttributePoints;
  final CharacterAttributes baseAttributes;
  final CharacterAttributes equipmentBonuses;
  final CharacterPath path;
  final String realm;
  final String title;
  final String? factionId;
  /// Absolute world-day index of birth; negative values represent years before the playable era.
  final int birthDay;

  int ageAtWorldDay(int worldDay, {int daysPerYear = 360}) {
    if (worldDay < 1 || daysPerYear <= 0 || worldDay < birthDay) {
      throw ArgumentError('人物出生纪年或当前世界日期无效');
    }
    return (worldDay - birthDay) ~/ daysPerYear;
  }

  CharacterAttributes get effectiveAttributes =>
      baseAttributes + equipmentBonuses;

  int get experienceToNextLevel => level * 100;

  PlayerCharacter gainExperience(int amount) {
    if (amount < 0) throw ArgumentError.value(amount, 'amount');
    var nextLevel = level;
    var remaining = experience + amount;
    var points = unspentAttributePoints;
    while (remaining >= nextLevel * 100) {
      remaining -= nextLevel * 100;
      nextLevel++;
      points += 5;
    }
    return copyWith(
      level: nextLevel,
      experience: remaining,
      unspentAttributePoints: points,
    );
  }

  PlayerCharacter allocateAttribute(String attribute, {int points = 1}) {
    if (points <= 0 || points > unspentAttributePoints) {
      throw ArgumentError('属性点数量无效或不足');
    }
    final current = baseAttributes;
    final updated = switch (attribute) {
      'vitality' => CharacterAttributes(
          vitality: current.vitality + points,
          spirit: current.spirit,
          attack: current.attack,
          defense: current.defense,
          speed: current.speed,
          comprehension: current.comprehension,
          constitution: current.constitution),
      'spirit' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit + points,
          attack: current.attack,
          defense: current.defense,
          speed: current.speed,
          comprehension: current.comprehension,
          constitution: current.constitution),
      'attack' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit,
          attack: current.attack + points,
          defense: current.defense,
          speed: current.speed,
          comprehension: current.comprehension,
          constitution: current.constitution),
      'defense' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit,
          attack: current.attack,
          defense: current.defense + points,
          speed: current.speed,
          comprehension: current.comprehension,
          constitution: current.constitution),
      'speed' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit,
          attack: current.attack,
          defense: current.defense,
          speed: current.speed + points,
          comprehension: current.comprehension,
          constitution: current.constitution),
      'comprehension' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit,
          attack: current.attack,
          defense: current.defense,
          speed: current.speed,
          comprehension: current.comprehension + points,
          constitution: current.constitution),
      'constitution' => CharacterAttributes(
          vitality: current.vitality,
          spirit: current.spirit,
          attack: current.attack,
          defense: current.defense,
          speed: current.speed,
          comprehension: current.comprehension,
          constitution: current.constitution + points),
      _ => throw ArgumentError.value(attribute, 'attribute', '未知属性'),
    };
    return copyWith(
      baseAttributes: updated,
      unspentAttributePoints: unspentAttributePoints - points,
    );
  }

  PlayerCharacter copyWith({
    String? name,
    int? level,
    int? experience,
    int? unspentAttributePoints,
    CharacterAttributes? baseAttributes,
    CharacterAttributes? equipmentBonuses,
    CharacterPath? path,
    String? realm,
    String? title,
    String? factionId,
    bool clearFaction = false,
    int? birthDay,
  }) =>
      PlayerCharacter(
        id: id,
        name: name ?? this.name,
        level: level ?? this.level,
        experience: experience ?? this.experience,
        unspentAttributePoints:
            unspentAttributePoints ?? this.unspentAttributePoints,
        baseAttributes: baseAttributes ?? this.baseAttributes,
        equipmentBonuses: equipmentBonuses ?? this.equipmentBonuses,
        path: path ?? this.path,
        realm: realm ?? this.realm,
        title: title ?? this.title,
        factionId: clearFaction ? null : factionId ?? this.factionId,
        birthDay: birthDay ?? this.birthDay,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'level': level,
        'experience': experience,
        'unspentAttributePoints': unspentAttributePoints,
        'baseAttributes': baseAttributes.toJson(),
        'equipmentBonuses': equipmentBonuses.toJson(),
        'path': path.name,
        'realm': realm,
        'title': title,
        'factionId': factionId,
        'birthDay': birthDay,
      };

  factory PlayerCharacter.fromJson(Map<String, Object?> json) =>
      PlayerCharacter(
        id: json['id']! as String,
        name: json['name']! as String,
        level: json['level'] as int? ?? 1,
        experience: json['experience'] as int? ?? 0,
        unspentAttributePoints: json['unspentAttributePoints'] as int? ?? 0,
        baseAttributes: CharacterAttributes.fromJson(
            Map<String, Object?>.from(json['baseAttributes'] as Map? ?? {})),
        equipmentBonuses: CharacterAttributes.fromJson(
            Map<String, Object?>.from(json['equipmentBonuses'] as Map? ?? {
              'vitality': 0, 'spirit': 0, 'attack': 0, 'defense': 0,
              'speed': 0, 'comprehension': 0, 'constitution': 0,
            })),
        path: CharacterPath.values.firstWhere(
          (value) => value.name == json['path'],
          orElse: () => CharacterPath.cultivation,
        ),
        realm: json['realm'] as String? ?? '凡人',
        title: json['title'] as String? ?? '初入尘世',
        factionId: json['factionId'] as String?,
        birthDay: json['birthDay'] as int? ?? -6479,
      );
}
