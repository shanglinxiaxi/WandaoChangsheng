enum GameItemCategory { consumable, material, seed, cosmetic, token, relic }

class GameItem {
  const GameItem({required this.id, required this.name, required this.category,
    this.stackLimit = 9999, this.description = ''})
      : assert(id != ''), assert(stackLimit > 0);
  final String id;
  final String name;
  final GameItemCategory category;
  final int stackLimit;
  final String description;
}

class GameItemCatalog {
  const GameItemCatalog._();
  static const items = <GameItem>[
    GameItem(id:'starter_supply',name:'启程礼包',category:GameItemCategory.consumable,description:'开启后获得修炼、培育与研究物资'),
    GameItem(id:'cultivation_supply',name:'修炼补给',category:GameItemCategory.consumable,description:'用于辅助修炼的基础补给'),
    GameItem(id:'seed_bundle',name:'培育种子包',category:GameItemCategory.seed,description:'用于种植系统的培育种子'),
    GameItem(id:'research_material',name:'研究材料',category:GameItemCategory.material,description:'用于研究与制造'),
    GameItem(id:'cosmetic_token',name:'外观凭证',category:GameItemCategory.cosmetic,description:'用于兑换外观内容'),
    GameItem(id:'companion_supply',name:'伙伴补给',category:GameItemCategory.consumable,description:'用于伙伴培养'),
    GameItem(id:'keepsake_token',name:'纪念收藏凭证',category:GameItemCategory.token,description:'纪念收藏兑换凭证'),
    GameItem(id:'exploration_clue',name:'探索线索',category:GameItemCategory.material,description:'用于解锁探索线索'),
    GameItem(id:'anniversary_token',name:'周年纪念凭证',category:GameItemCategory.token,description:'年度纪念凭证'),
    GameItem(id:'title_token',name:'称号凭证',category:GameItemCategory.token,description:'用于兑换称号'),
    GameItem(id:'legacy_relic',name:'传承遗物',category:GameItemCategory.relic,description:'长期旅程的传承收藏'),
    GameItem(id:'spirit_stone',name:'灵石',category:GameItemCategory.material,description:'修行、阵法与交易通用资源'),
  ];
  static const bundleContents = <String, Map<String, int>>{
    'starter_supply': {'cultivation_supply': 2, 'seed_bundle': 1, 'research_material': 2, 'spirit_stone': 5},
    'cultivation_supply': {'spirit_stone': 5},
    'companion_supply': {'keepsake_token': 1, 'spirit_stone': 3},
  };
  static final byId = {for (final item in items) item.id: item};
  static GameItem? get(String id) => byId[id];
}
