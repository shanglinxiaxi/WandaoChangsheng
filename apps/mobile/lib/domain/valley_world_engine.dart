import 'dart:convert';

enum ValleyActionType {
  harvest,
  store,
  transport,
  openTrade,
  collectTax,
  buildGranary,
  relief,
  rest,
  advanceDay,
}

class ValleyWorldState {
  const ValleyWorldState({
    this.worldId = 'hegu_zhou',
    this.day = 1,
    this.fieldGrain = 0,
    this.grain = 100,
    this.marketGrain = 0,
    this.treasury = 80,
    this.granaryCapacity = 120,
    this.transportCapacity = 20,
    this.order = 60,
    this.grainPrice = 10,
    this.population = 100,
    this.farmland = 5,
    this.lastHarvestDay = 0,
    this.lastTaxDay = 0,
    this.actorId = 'governor_1',
    this.actorName = '河谷州主事',
    this.actorRole = 'governor',
    this.actorSkill = 2,
    this.actorEnergy = 10,
    this.tutorialStep = 0,
  })  : assert(worldId != ''),
        assert(day > 0),
        assert(fieldGrain >= 0),
        assert(grain >= 0),
        assert(marketGrain >= 0),
        assert(treasury >= 0),
        assert(granaryCapacity >= 0),
        assert(transportCapacity >= 0),
        assert(order >= 0 && order <= 100),
        assert(grainPrice > 0),
        assert(population >= 0),
        assert(farmland >= 0),
        assert(lastHarvestDay >= 0),
        assert(lastTaxDay >= 0),
        assert(actorId != ''),
        assert(actorName != ''),
        assert(actorRole != ''),
        assert(actorSkill >= 0),
        assert(actorEnergy >= 0 && actorEnergy <= 10),
        assert(tutorialStep >= 0);

  final String worldId;
  final int day;
  final int fieldGrain;
  final int grain;
  final int marketGrain;
  final int treasury;
  final int granaryCapacity;
  final int transportCapacity;
  final int order;
  final int grainPrice;
  final int population;
  final int farmland;
  final int lastHarvestDay;
  final int lastTaxDay;
  final String actorId;
  final String actorName;
  final String actorRole;
  final int actorSkill;
  final int actorEnergy;
  final int tutorialStep;

  Map<String, Object> toJson() => {
        'worldId': worldId,
        'day': day,
        'fieldGrain': fieldGrain,
        'grain': grain,
        'marketGrain': marketGrain,
        'treasury': treasury,
        'granaryCapacity': granaryCapacity,
        'transportCapacity': transportCapacity,
        'order': order,
        'grainPrice': grainPrice,
        'population': population,
        'farmland': farmland,
        'lastHarvestDay': lastHarvestDay,
        'lastTaxDay': lastTaxDay,
        'actorId': actorId,
        'actorName': actorName,
        'actorRole': actorRole,
        'actorSkill': actorSkill,
        'actorEnergy': actorEnergy,
        'tutorialStep': tutorialStep,
      };

  factory ValleyWorldState.fromJson(Map<String, dynamic> json) =>
      ValleyWorldState(
        worldId: json['worldId'] as String? ?? 'hegu_zhou',
        day: json['day'] as int? ?? 1,
        fieldGrain: json['fieldGrain'] as int? ?? 0,
        grain: json['grain'] as int? ?? 100,
        marketGrain: json['marketGrain'] as int? ?? 0,
        treasury: json['treasury'] as int? ?? 80,
        granaryCapacity: json['granaryCapacity'] as int? ?? 120,
        transportCapacity: json['transportCapacity'] as int? ?? 20,
        order: json['order'] as int? ?? 60,
        grainPrice: json['grainPrice'] as int? ?? 10,
        population: json['population'] as int? ?? 100,
        farmland: json['farmland'] as int? ?? 5,
        lastHarvestDay: json['lastHarvestDay'] as int? ?? 0,
        lastTaxDay: json['lastTaxDay'] as int? ?? 0,
        actorId: json['actorId'] as String? ?? 'governor_1',
        actorName: json['actorName'] as String? ?? '河谷州主事',
        actorRole: json['actorRole'] as String? ?? 'governor',
        actorSkill: json['actorSkill'] as int? ?? 2,
        actorEnergy: json['actorEnergy'] as int? ?? 10,
        tutorialStep: json['tutorialStep'] as int? ?? 0,
      );

  ValleyWorldState copyWith({
    int? day,
    int? fieldGrain,
    int? grain,
    int? marketGrain,
    int? treasury,
    int? granaryCapacity,
    int? transportCapacity,
    int? order,
    int? grainPrice,
    int? population,
    int? farmland,
    int? lastHarvestDay,
    int? lastTaxDay,
    int? actorSkill,
    int? actorEnergy,
    int? tutorialStep,
  }) =>
      ValleyWorldState(
        worldId: worldId,
        day: day ?? this.day,
        fieldGrain: fieldGrain ?? this.fieldGrain,
        grain: grain ?? this.grain,
        marketGrain: marketGrain ?? this.marketGrain,
        treasury: treasury ?? this.treasury,
        granaryCapacity: granaryCapacity ?? this.granaryCapacity,
        transportCapacity: transportCapacity ?? this.transportCapacity,
        order: order ?? this.order,
        grainPrice: grainPrice ?? this.grainPrice,
        population: population ?? this.population,
        farmland: farmland ?? this.farmland,
        lastHarvestDay: lastHarvestDay ?? this.lastHarvestDay,
        lastTaxDay: lastTaxDay ?? this.lastTaxDay,
        actorSkill: actorSkill ?? this.actorSkill,
        actorEnergy: actorEnergy ?? this.actorEnergy,
        tutorialStep: tutorialStep ?? this.tutorialStep,
      );
}

class ValleyResourceDelta {
  const ValleyResourceDelta(this.resource, this.delta)
      : assert(resource != ''),
        assert(delta != 0);
  final String resource;
  final int delta;
}

class ValleyActionResult {
  const ValleyActionResult({
    required this.state,
    required this.actionId,
    required this.action,
    required this.actorId,
    required this.summary,
    required this.deltas,
    required this.eventId,
  });

  final ValleyWorldState state;
  final String actionId;
  final ValleyActionType action;
  final String actorId;
  final String summary;
  final List<ValleyResourceDelta> deltas;
  final String eventId;
}

class ValleyWorldEngine {
  const ValleyWorldEngine();

  ValleyWorldState advanceDateForReconciliation(ValleyWorldState state) {
    if (state.day < 1) throw StateError('河谷日期无效，无法执行日期修复');
    return state.copyWith(day: state.day + 1);
  }

  ValleyActionResult apply(
    ValleyWorldState state, {
    required String actionId,
    required ValleyActionType action,
    String? actorId,
  }) {
    if (actionId.trim().isEmpty) throw ArgumentError('行动编号不能为空');
    final actingId = actorId ?? state.actorId;
    if (actingId != state.actorId) throw StateError('行动者不属于当前河谷州主事档案');
    if (action != ValleyActionType.rest && action != ValleyActionType.advanceDay && state.actorEnergy < 1) {
      throw StateError('行动精力不足，请先休整');
    }
    late ValleyWorldState next;
    late String summary;
    final deltas = <ValleyResourceDelta>[];

    switch (action) {
      case ValleyActionType.harvest:
        if (state.farmland == 0) throw StateError('没有可耕作土地');
        if (state.lastHarvestDay > 0 && state.day - state.lastHarvestDay < 90) {
          throw StateError('距离上次收获不足一个生产季度');
        }
        if (state.fieldGrain > 0) throw StateError('田间仍有未入仓粮食，请先安排入仓');
        final produced = state.farmland * (8 + state.actorSkill);
        next = state.copyWith(
          fieldGrain: state.fieldGrain + produced,
          lastHarvestDay: state.day,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas.add(ValleyResourceDelta('field_grain', produced));
        summary = '${state.actorName}组织耕作，田间收获 $produced 石，尚未入仓';
        break;
      case ValleyActionType.store:
        final room = state.granaryCapacity - state.grain;
        final stored = state.fieldGrain < room ? state.fieldGrain : room;
        if (stored <= 0) throw StateError('仓廪已满或田间没有待入仓粮食');
        next = state.copyWith(
          fieldGrain: state.fieldGrain - stored,
          grain: state.grain + stored,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas
          ..add(ValleyResourceDelta('field_grain', -stored))
          ..add(ValleyResourceDelta('grain', stored));
        summary = '完成粮食入仓 $stored 石；田间余粮 ${state.fieldGrain - stored} 石';
        break;
      case ValleyActionType.transport:
        final moved = state.grain < state.transportCapacity
            ? state.grain
            : state.transportCapacity;
        if (moved <= 0) throw StateError('仓廪无粮或运输能力为零');
        final cost = (moved + 9) ~/ 10;
        if (state.treasury < cost) throw StateError('官库资金不足，无法支付运输费用 $cost 两');
        next = state.copyWith(
          grain: state.grain - moved,
          marketGrain: state.marketGrain + moved,
          treasury: state.treasury - cost,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas
          ..add(ValleyResourceDelta('grain', -moved))
          ..add(ValleyResourceDelta('market_grain', moved))
          ..add(ValleyResourceDelta('treasury', -cost));
        summary = '运输粮食 $moved 石至市场，运费 $cost 两';
        break;
      case ValleyActionType.openTrade:
        if (state.marketGrain <= 0) throw StateError('市场没有可交易粮食，请先安排运输');
        final sold = state.marketGrain;
        final revenue = sold * state.grainPrice;
        next = state.copyWith(
          marketGrain: 0,
          treasury: state.treasury + revenue,
          grainPrice: state.grainPrice > 1 ? state.grainPrice - 1 : 1,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas
          ..add(ValleyResourceDelta('market_grain', -sold))
          ..add(ValleyResourceDelta('treasury', revenue));
        summary = '售出市场粮食 $sold 石，按当前价格收入 $revenue 两';
        break;
      case ValleyActionType.collectTax:
        if (state.lastTaxDay > 0 && state.day - state.lastTaxDay < 90) {
          throw StateError('本季度税粮已经征收，需等待下一征收周期');
        }
        final tax = (state.population + 19) ~/ 20;
        if (tax <= 0) throw StateError('当前人口不足以形成税粮');
        next = state.copyWith(
          grain: state.grain + tax,
          lastTaxDay: state.day,
          order: (state.order - 1).clamp(0, 100).toInt(),
          actorEnergy: state.actorEnergy - 1,
        );
        if (state.grain + tax > state.granaryCapacity) {
          throw StateError('仓储空间不足，无法征收入库税粮');
        }
        deltas.add(ValleyResourceDelta('grain', tax));
        deltas.add(const ValleyResourceDelta('order', -1));
        summary = '按人口规模征收税粮 $tax 石；征收会轻微影响地方秩序';
        break;
      case ValleyActionType.buildGranary:
        if (state.treasury < 20) throw StateError('官库资金不足，无法修建仓廪');
        next = state.copyWith(
          treasury: state.treasury - 20,
          granaryCapacity: state.granaryCapacity + 50,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas
          ..add(const ValleyResourceDelta('treasury', -20))
          ..add(const ValleyResourceDelta('granary_capacity', 50));
        summary = '投入 20 两修建仓廪，储粮上限增加 50 石';
        break;
      case ValleyActionType.relief:
        if (state.treasury < 15) throw StateError('官库资金不足，无法拨款赈济');
        final reliefGrain = state.population < 10 ? state.population : 10;
        if (state.grain < reliefGrain || reliefGrain == 0) {
          throw StateError('仓廪粮食不足，无法完成赈济');
        }
        next = state.copyWith(
          treasury: state.treasury - 15,
          grain: state.grain - reliefGrain,
          order: (state.order + 10).clamp(0, 100).toInt(),
          actorEnergy: state.actorEnergy - 1,
        );
        deltas
          ..add(const ValleyResourceDelta('treasury', -15))
          ..add(ValleyResourceDelta('grain', -reliefGrain))
          ..add(const ValleyResourceDelta('order', 10));
        summary = '拨款 15 两并发放粮食 $reliefGrain 石，地方秩序改善';
        break;
      case ValleyActionType.advanceDay:
        next = state;
        summary = '世界时间推进一日，社会系统同步结算';
        break;
      case ValleyActionType.rest:
        final restored = (state.actorEnergy + 5).clamp(0, 10).toInt();
        if (restored == state.actorEnergy) throw StateError('精力充沛，无需休整');
        next = state.copyWith(actorEnergy: restored);
        summary = '${state.actorName}休整一日，恢复 5 点行动精力';
        break;
    }

    next = next.copyWith(day: state.day + 1);
    final step = action == ValleyActionType.advanceDay
        ? state.tutorialStep
        : (state.tutorialStep < 6 ? state.tutorialStep + 1 : 6);
    next = next.copyWith(tutorialStep: step);
    return ValleyActionResult(
      state: next,
      actionId: actionId,
      action: action,
      actorId: actingId,
      summary: summary,
      deltas: List.unmodifiable(deltas),
      eventId: 'event:$actionId',
    );
  }

  String encodeState(ValleyWorldState state) => jsonEncode(state.toJson());
}
