import 'dungeon.dart';

class DungeonGenerator {
  static const _ecologies = [
    '青木灵境', '赤炎荒原', '寒渊古泽', '浮空遗迹', '幽影森林', '星陨矿域'
  ];
  static const _resourcePools = [
    ['青灵草', '木灵露', '藤心'],
    ['炎晶', '赤铜', '地火砂'],
    ['寒玉', '霜莲', '玄冰髓'],
    ['浮空石', '古代符片', '云纹木'],
    ['幽影苔', '魂尘', '夜明砂'],
    ['星铁', '陨星砂', '辉光晶']
  ];

  Dungeon generate(int seed) {
    final random = _SeededRandom(seed);
    final index = random.nextInt(_ecologies.length);
    final pool = _resourcePools[index];
    final resources = <String>{
      pool[random.nextInt(pool.length)],
      pool[random.nextInt(pool.length)],
    }.toList()
      ..sort();
    final safeSeed = seed & 0x7fffffff;
    return Dungeon(
      id: 'dungeon-${safeSeed.toRadixString(16)}',
      name: '${_ecologies[index]}·秘境',
      seed: safeSeed,
      ecology: _ecologies[index],
      resources: resources,
      danger: 1 + random.nextInt(10),
    );
  }
}

class _SeededRandom {
  _SeededRandom(int seed) : _state = seed & 0x7fffffff;
  int _state;

  int nextInt(int max) {
    _state = (1103515245 * _state + 12345) & 0x7fffffff;
    return _state % max;
  }
}
