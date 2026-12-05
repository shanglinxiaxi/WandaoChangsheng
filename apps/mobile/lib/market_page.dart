import 'package:flutter/material.dart';

import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/world_economy.dart';
import 'domain/world_transaction_engine.dart';
import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  final _repository = CoreGameRepository();
  final _quantity = TextEditingController(text: '1');
  final _price = TextEditingController(text: '4');
  PlayerCharacter? _player;
  IntegratedWorldState? _world;
  WorldOrderSide _side = WorldOrderSide.buy;
  String _good = 'grain';
  bool _loading = true;
  bool _busy = false;
  String _message = '挂单会冻结对应资金或库存；每日世界结算时按价格与时间撮合。';
  ProgressionNames _names = const ProgressionNames();

  String get _accountId => 'market-player:${_player!.id}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final characters = await _repository.loadCharacters();
      if (characters.isEmpty) {
        if (mounted) { setState(() => _loading = false); }
        return;
      }
      final player = characters.first;
      var world = await _repository.loadIntegratedWorldState();
      final names = await ProgressionNamesRepository().load();
      world = await _ensureMarket(world, player);
      if (!mounted) return;
      setState(() {
        _player = player;
        _world = world;
        _names = names;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
        _loading = false;
        _message = '交易市场读取失败：$error';
        });
      }
    }
  }

  Future<IntegratedWorldState> _ensureMarket(
    IntegratedWorldState world,
    PlayerCharacter player,
  ) async {
    final playerId = 'market-player:${player.id}';
    const merchantId = 'market-maker:river';
    final accounts = world.economy.accounts.toList();
    final orders = world.economy.orders.toList();
    final entries = world.economy.accountEntries.toList();
    var changed = false;

    if (!accounts.any((item) => item.id == playerId)) {
      accounts.add(WorldEconomicAccount(
        id: playerId,
        ownerId: player.id,
        regionId: 'river',
        cash: 1000,
        creditLimit: 0,
      ));
      entries.add(WorldAccountEntry(
        id: 'market-start:${player.id}',
        day: world.society.day,
        accountId: playerId,
        category: 'starting_purse',
        cashDelta: 1000,
        cashBalanceAfter: 1000,
        referenceId: player.id,
      ));
      changed = true;
    }

    var merchantIndex = accounts.indexWhere((item) => item.id == merchantId);
    if (merchantIndex < 0) {
      accounts.add(const WorldEconomicAccount(
        id: merchantId,
        ownerId: 'river-market',
        regionId: 'river',
        cash: 10000,
      ));
      merchantIndex = accounts.length - 1;
      entries.add(WorldAccountEntry(
        id: 'market-maker-start',
        day: world.society.day,
        accountId: merchantId,
        category: 'market_seed_capital',
        cashDelta: 10000,
        cashBalanceAfter: 10000,
      ));
      changed = true;
    }

    const offers = <(String, int, int)>[
      ('grain', 120, 4),
      ('wood', 60, 7),
      ('herbs', 30, 12),
      ('stone', 80, 6),
      ('spirit_stone', 20, 18),
    ];
    for (final offer in offers) {
      final id = 'seed-river-${offer.$1}';
      if (!orders.any((item) => item.id == id)) {
        orders.add(WorldMarketOrder(
          id: id,
          regionId: 'river',
          accountId: merchantId,
          good: offer.$1,
          side: WorldOrderSide.sell,
          quantity: offer.$2,
          remaining: offer.$2,
          unitPrice: offer.$3,
          placedDay: world.society.day,
        ));
        changed = true;
      }
    }

    var merchantCash = accounts[merchantIndex].cash;
    const bids = <(String, int, int)>[
      ('grain', 100, 3),
      ('wood', 40, 5),
      ('herbs', 20, 9),
      ('stone', 50, 4),
      ('spirit_stone', 10, 15),
    ];
    for (final bid in bids) {
      final id = 'seed-bid-river-${bid.$1}';
      if (!orders.any((item) => item.id == id)) {
        final reserve = bid.$2 * bid.$3;
        if (merchantCash < reserve) throw StateError('集市做市资金不足，不能建立初始求购单');
        merchantCash -= reserve;
        orders.add(WorldMarketOrder(
          id: id,
          regionId: 'river',
          accountId: merchantId,
          good: bid.$1,
          side: WorldOrderSide.buy,
          quantity: bid.$2,
          remaining: bid.$2,
          unitPrice: bid.$3,
          placedDay: world.society.day,
          reservedCash: reserve,
        ));
        entries.add(WorldAccountEntry(
          id: '$id:reserve',
          day: world.society.day,
          accountId: merchantId,
          category: 'market_buy_reserve',
          cashDelta: -reserve,
          cashBalanceAfter: merchantCash,
          referenceId: id,
        ));
        changed = true;
      }
    }
    if (merchantCash != accounts[merchantIndex].cash) {
      accounts[merchantIndex] = accounts[merchantIndex].copyWith(cash: merchantCash);
    }

    if (!changed) return world;
    final updated = IntegratedWorldState(
      society: world.society,
      land: world.land,
      buildings: world.buildings,
      projects: world.projects,
      stocks: world.stocks,
      health: world.health,
      contractors: world.contractors,
      events: world.events,
      schemaVersion: world.schemaVersion,
      map: world.map,
      economy: world.economy.copyWith(
        accounts: accounts,
        orders: orders,
        accountEntries: entries,
      ),
    );
    await _repository.saveIntegratedWorldState(updated);
    return updated;
  }

  WorldEconomicAccount? get _playerAccount {
    final world = _world;
    final player = _player;
    if (world == null || player == null) return null;
    for (final account in world.economy.accounts) {
      if (account.id == _accountId) return account;
    }
    return null;
  }

  Future<void> _placeOrder() async {
    final world = _world;
    final player = _player;
    final account = _playerAccount;
    if (world == null || player == null || account == null || _busy) return;
    final quantity = int.tryParse(_quantity.text);
    final price = int.tryParse(_price.text);
    if (quantity == null || price == null || quantity < 1 || price < 1) {
      setState(() => _message = '数量和单价必须是大于零的整数。');
      return;
    }
    if (_side == WorldOrderSide.sell && (account.inventory[_good] ?? 0) < quantity) {
      setState(() => _message = '账户中没有足够的${_goodName(_good)}可供卖出。');
      return;
    }
    setState(() => _busy = true);
    try {
      final id = 'market-order-${DateTime.now().microsecondsSinceEpoch}';
      final intent = WorldIntent(
        id: 'intent:$id',
        type: WorldIntentType.manageEconomy,
        regionId: 'river',
        requesterId: player.id,
        economyIntent: WorldEconomyIntent(
          action: WorldEconomyAction.placeOrder,
          id: id,
          accountId: account.id,
          orderSide: _side,
          good: _good,
          quantity: quantity,
          unitPrice: price,
        ),
      );
      final result = await _repository.executeIntegratedWorldTick(
        tickId: 'market-place:$id',
        initialState: world,
        intents: [intent],
        advanceDay: false,
      );
      if (!mounted) return;
      setState(() {
        _world = result.state;
        _message = result.summaries.join('；');
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '挂单失败：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  Future<void> _cancel(WorldMarketOrder order) async {
    final world = _world;
    final player = _player;
    if (world == null || player == null || _busy) return;
    setState(() => _busy = true);
    try {
      final intent = WorldIntent(
        id: 'intent:cancel:${order.id}',
        type: WorldIntentType.manageEconomy,
        regionId: order.regionId,
        requesterId: player.id,
        economyIntent: WorldEconomyIntent(
          action: WorldEconomyAction.cancelOrder,
          id: order.id,
        ),
      );
      final result = await _repository.executeIntegratedWorldTick(
        tickId: 'market-cancel:${order.id}:${DateTime.now().microsecondsSinceEpoch}',
        initialState: world,
        intents: [intent],
        advanceDay: false,
      );
      if (!mounted) return;
      setState(() {
        _world = result.state;
        _message = result.summaries.join('；');
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '撤单失败：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  String _goodName(String good) => switch (good) {
    'grain' => '粮食',
    'wood' => '木材',
    'herbs' => '灵草',
    'stone' => '石材',
    'spirit_stone' => '灵石',
    'iron' => '铁料',
    'salt' => '食盐',
    _ => good,
  };

  String _sideName(WorldOrderSide side) => side == WorldOrderSide.buy ? '求购' : '出售';

  @override
  Widget build(BuildContext context) {
    final world = _world;
    final account = _playerAccount;
    final openOrders = world?.economy.orders.where((item) => item.isOpen && item.regionId == 'river').toList() ?? [];
    final ownOrders = openOrders.where((item) => item.accountId == account?.id).toList();
    final trades = world?.economy.accountEntries.where((entry) => entry.accountId == account?.id).toList().reversed.toList() ?? [];
    return Scaffold(
      appBar: AppBar(title: Text('万界交易 · ${_names.regionName('river')}集市')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _player == null || world == null || account == null
              ? const Center(child: Text('请先创建人物，再进入万界交易。'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _wallet(account, world.society.day),
                    const SizedBox(height: 14),
                    const Text('发布订单', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _panel(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<WorldOrderSide>(
                          segments: const [
                            ButtonSegment(value: WorldOrderSide.buy, label: Text('求购')),
                            ButtonSegment(value: WorldOrderSide.sell, label: Text('出售')),
                          ],
                          selected: {_side},
                          onSelectionChanged: _busy ? null : (value) => setState(() => _side = value.first),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: _good,
                          decoration: const InputDecoration(labelText: '交易品类'),
                          items: const ['grain', 'wood', 'herbs', 'stone', 'spirit_stone'].map((good) =>
                            DropdownMenuItem(value: good, child: Text(_goodName(good)))).toList(),
                          onChanged: _busy ? null : (value) => setState(() { if (value != null) _good = value; }),
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: TextField(
                            controller: _quantity,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: '数量'),
                          )),
                          const SizedBox(width: 12),
                          Expanded(child: TextField(
                            controller: _price,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: '单价（铜钱）'),
                          )),
                        ]),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _busy ? null : _placeOrder,
                            child: Text(_busy ? '正在处理…' : '提交${_sideName(_side)}订单'),
                          ),
                        ),
                        const Text('买单会冻结铜钱；卖单会冻结商品。未成交订单可以撤销并释放资产。',
                          style: TextStyle(color: Colors.white54, fontSize: 12)),
                      ],
                    )),
                    const SizedBox(height: 14),
                    const Text('河谷订单簿', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _panel(openOrders.isEmpty
                      ? const Text('当前没有挂单。')
                      : Column(children: openOrders.map((order) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${_goodName(order.good)} · ${_sideName(order.side)}'),
                        subtitle: Text('剩余 ${order.remaining}/${order.quantity} · 第${order.placedDay}日挂单'),
                        trailing: Text('${order.unitPrice} 铜钱'),
                      )).toList())),
                    const SizedBox(height: 14),
                    const Text('我的挂单', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _panel(ownOrders.isEmpty
                      ? const Text('暂无未成交订单。')
                      : Column(children: ownOrders.map((order) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${_goodName(order.good)} · ${_sideName(order.side)}'),
                        subtitle: Text('剩余 ${order.remaining} · 单价 ${order.unitPrice}'),
                        trailing: TextButton(
                          onPressed: _busy ? null : () => _cancel(order),
                          child: const Text('撤单'),
                        ),
                      )).toList())),
                    const SizedBox(height: 14),
                    const Text('账户流水', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _panel(trades.isEmpty
                      ? const Text('暂无交易流水。')
                      : Column(children: trades.take(12).map((entry) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_entryName(entry.category)),
                        subtitle: Text('第${entry.day}日 · ${entry.referenceId ?? ''}'),
                        trailing: Text(entry.cashDelta >= 0 ? '+${entry.cashDelta}' : '${entry.cashDelta}'),
                      )).toList())),
                    const SizedBox(height: 12),
                    _panel(Text(_message, style: const TextStyle(height: 1.5))),
                    const SizedBox(height: 8),
                    const Text('撮合规则：世界推进一日时，系统按买价优先、卖价优先与挂单时间撮合；本页挂单不会直接凭空成交。',
                      style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5)),
                  ],
                ),
    );
  }

  String _entryName(String category) => switch (category) {
    'starting_purse' => '启程资金',
    'market_buy_reserve' => '买单冻结',
    'market_buy_release' => '买单资金退回',
    'market_sale_proceeds' => '出售收入',
    'market_purchase' => '购买入账',
    'market_price_refund' => '差价退还',
    _ => category,
  };

  Widget _wallet(WorldEconomicAccount account, int day) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: const LinearGradient(
        colors: [Color(0xFF4A402C), Color(0xFF20232B)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF9A8050)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('个人商号账户', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
      const SizedBox(height: 8),
      Text('${account.cash} 铜钱', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text('信用额度 ${account.creditLimit} · ${_names.regionName('river')} · 世界第$day日',
        style: const TextStyle(color: Colors.white70)),
    ]),
  );

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF20232B),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF393B42)),
    ),
    child: child,
  );
}
