import 'dart:convert';

enum ValleyActionType { harvest, buildGranary, openTrade, relief, rest }

class ValleyWorldState {
  const ValleyWorldState({
    this.worldId = 'hegu_zhou',
    this.day = 1,
    this.grain = 100,
    this.treasury = 80,
    this.granaryCapacity = 120,
    this.order = 60,
    this.grainPrice = 10,
    this.actorEnergy = 10,
    this.tutorialStep = 0,
  })  : assert(worldId != ''),
        assert(day > 0),
        assert(grain >= 0),
        assert(treasury >= 0),
        assert(granaryCapacity >= 0),
        assert(order >= 0 && order <= 100),
        assert(grainPrice > 0),
        assert(actorEnergy >= 0),
        assert(tutorialStep >= 0);

  final String worldId;
  final int day;
  final int grain;
  final int treasury;
  final int granaryCapacity;
  final int order;
  final int grainPrice;
  final int actorEnergy;
  final int tutorialStep;

  Map<String, Object> toJson() => {
        'worldId': worldId,
        'day': day,
        'grain': grain,
        'treasury': treasury,
        'granaryCapacity': granaryCapacity,
        'order': order,
        'grainPrice': grainPrice,
        'actorEnergy': actorEnergy,
        'tutorialStep': tutorialStep,
      };

  factory ValleyWorldState.fromJson(Map<String, dynamic> json) =>
      ValleyWorldState(
        worldId: json['worldId'] as String? ?? 'hegu_zhou',
        day: json['day'] as int? ?? 1,
        grain: json['grain'] as int? ?? 100,
        treasury: json['treasury'] as int? ?? 80,
        granaryCapacity: json['granaryCapacity'] as int? ?? 120,
        order: json['order'] as int? ?? 60,
        grainPrice: json['grainPrice'] as int? ?? 10,
        actorEnergy: json['actorEnergy'] as int? ?? 10,
        tutorialStep: json['tutorialStep'] as int? ?? 0,
      );

  ValleyWorldState copyWith({
    int? day,
    int? grain,
    int? treasury,
    int? granaryCapacity,
    int? order,
    int? grainPrice,
    int? actorEnergy,
    int? tutorialStep,
  }) =>
      ValleyWorldState(
        worldId: worldId,
        day: day ?? this.day,
        grain: grain ?? this.grain,
        treasury: treasury ?? this.treasury,
        granaryCapacity: granaryCapacity ?? this.granaryCapacity,
        order: order ?? this.order,
        grainPrice: grainPrice ?? this.grainPrice,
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
    required this.summary,
    required this.deltas,
    required this.eventId,
  });

  final ValleyWorldState state;
  final String actionId;
  final ValleyActionType action;
  final String summary;
  final List<ValleyResourceDelta> deltas;
  final String eventId;
}

class ValleyWorldEngine {
  const ValleyWorldEngine();

  ValleyActionResult apply(
    ValleyWorldState state, {
    required String actionId,
    required ValleyActionType action,
  }) {
    if (actionId.trim().isEmpty) throw ArgumentError('行动编号不能为空');
    if (action != ValleyActionType.rest && state.actorEnergy < 1) {
      throw StateError('精力不足，需先休整');
    }
    late ValleyWorldState next;
    late String summary;
    final deltas = <ValleyResourceDelta>[];

    switch (action) {
      case ValleyActionType.harvest:
        final amount = state.granaryCapacity - state.grain;
        if (amount <= 0) throw StateError('仓廪已满，不能继续入粮');
        final produced = amount < 30 ? amount : 30;
        next = state.copyWith(
          grain: state.grain + produced,
          grainPrice: state.grainPrice > 1 ? state.grainPrice - 1 : 1,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas.add(ValleyResourceDelta('grain', produced));
        summary = '组织收储，入仓粮食 $produced 石；粮价随供给增加小幅回落';
        break;
      case ValleyActionType.buildGranary:
        if (state.treasury < 20) throw StateError('官库资金不足，无法修建仓廪');
        next = state.copyWith(
          treasury: state.treasury - 20,
          granaryCapacity: state.granaryCapacity + 50,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas.add(const ValleyResourceDelta('treasury', -20));
        deltas.add(const ValleyResourceDelta('granary_capacity', 50));
        summary = '投入 20 两修建仓廪，储粮上限增加 50 石';
        break;
      case ValleyActionType.openTrade:
        if (state.grain < 20) throw StateError('现有库存不足 20 石，无法按计划开仓贸易');
        final revenue = 20 * state.grainPrice;
        next = state.copyWith(
          grain: state.grain - 20,
          treasury: state.treasury + revenue,
          grainPrice: state.grainPrice + 1,
          actorEnergy: state.actorEnergy - 1,
        );
        deltas.add(const ValleyResourceDelta('grain', -20));
        deltas.add(ValleyResourceDelta('treasury', revenue));
        summary = '向外地售粮 20 石，收入 $revenue 两；本地粮价小幅回升';
        break;
      case ValleyActionType.rest:
        final restored = (state.actorEnergy + 5).clamp(0, 10).toInt();
        if (restored == state.actorEnergy) throw StateError('精力充沛，无需休整');
        next = state.copyWith(actorEnergy: restored);
        summary = '休整一日，恢复 5 点行动精力';
        break;
      case ValleyActionType.relief:
        if (state.treasury < 15) throw StateError('官库资金不足，无法拨款赈济');
        if (state.grain < 10) throw StateError('仓廪粮食不足 10 石，无法完成赈济');
        next = state.copyWith(
          treasury: state.treasury - 15,
          grain: state.grain - 10,
          order: (state.order + 10).clamp(0, 100).toInt(),
          actorEnergy: state.actorEnergy - 1,
        );
        deltas.add(const ValleyResourceDelta('treasury', -15));
        deltas.add(const ValleyResourceDelta('grain', -10));
        deltas.add(const ValleyResourceDelta('order', 10));
        summary = '拨款 15 两并发放粮食 10 石，地方秩序改善';
        break;
    }

    next = next.copyWith(day: state.day + 1);
    final step = state.tutorialStep < 4 ? state.tutorialStep + 1 : 4;
    next = next.copyWith(tutorialStep: step);
    return ValleyActionResult(
      state: next,
      actionId: actionId,
      action: action,
      summary: summary,
      deltas: List.unmodifiable(deltas),
      eventId: 'event:$actionId',
    );
  }

  String encodeState(ValleyWorldState state) => jsonEncode(state.toJson());
}
