enum WorldOrderSide { buy, sell }
enum WorldEconomyAction { placeOrder, cancelOrder, issueCredit, repayDebt, createLease, endLease, registerEmployment, endEmployment, payContractPenalty }

class WorldEconomicAccount {
  const WorldEconomicAccount({
    required this.id,
    required this.ownerId,
    required this.regionId,
    this.cash = 0,
    this.creditLimit = 0,
    this.inventory = const <String, int>{},
  });

  final String id;
  final String ownerId;
  final String regionId;
  final int cash;
  final int creditLimit;
  final Map<String, int> inventory;

  WorldEconomicAccount copyWith({
    String? regionId,
    int? cash,
    int? creditLimit,
    Map<String, int>? inventory,
  }) => WorldEconomicAccount(
    id: id, ownerId: ownerId, regionId: regionId ?? this.regionId,
    cash: cash ?? this.cash, creditLimit: creditLimit ?? this.creditLimit,
    inventory: inventory ?? this.inventory,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'ownerId': ownerId, 'regionId': regionId,
    'cash': cash, 'creditLimit': creditLimit, 'inventory': inventory,
  };

  factory WorldEconomicAccount.fromJson(Map<String, dynamic> json) => WorldEconomicAccount(
    id: json['id'] as String,
    ownerId: json['ownerId'] as String,
    regionId: json['regionId'] as String,
    cash: json['cash'] as int? ?? 0,
    creditLimit: json['creditLimit'] as int? ?? 0,
    inventory: Map<String, int>.from(json['inventory'] as Map? ?? const <String, int>{}),
  );
}

class WorldMarketOrder {
  const WorldMarketOrder({
    required this.id,
    required this.regionId,
    required this.accountId,
    required this.good,
    required this.side,
    required this.quantity,
    required this.remaining,
    required this.unitPrice,
    required this.placedDay,
    this.reservedCash = 0,
  });

  final String id;
  final String regionId;
  final String accountId;
  final String good;
  final WorldOrderSide side;
  final int quantity;
  final int remaining;
  final int unitPrice;
  final int placedDay;
  final int reservedCash;

  bool get isOpen => remaining > 0;

  WorldMarketOrder copyWith({int? remaining, int? reservedCash}) => WorldMarketOrder(
    id: id, regionId: regionId, accountId: accountId, good: good, side: side,
    quantity: quantity, remaining: remaining ?? this.remaining,
    unitPrice: unitPrice, placedDay: placedDay,
    reservedCash: reservedCash ?? this.reservedCash,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'regionId': regionId, 'accountId': accountId, 'good': good,
    'side': side.name, 'quantity': quantity, 'remaining': remaining,
    'unitPrice': unitPrice, 'placedDay': placedDay, 'reservedCash': reservedCash,
  };

  factory WorldMarketOrder.fromJson(Map<String, dynamic> json) => WorldMarketOrder(
    id: json['id'] as String, regionId: json['regionId'] as String,
    accountId: json['accountId'] as String, good: json['good'] as String,
    side: WorldOrderSide.values.byName(json['side'] as String),
    quantity: json['quantity'] as int, remaining: json['remaining'] as int,
    unitPrice: json['unitPrice'] as int, placedDay: json['placedDay'] as int,
    reservedCash: json['reservedCash'] as int? ?? 0,
  );
}

class WorldDebtRecord {
  const WorldDebtRecord({
    required this.id,
    required this.borrowerAccountId,
    required this.lenderAccountId,
    required this.principal,
    required this.outstanding,
    required this.interestRateBps,
    required this.dueDay,
    required this.lastAccruedDay,
    this.interestRemainder = 0,
  });

  final String id;
  final String borrowerAccountId;
  final String lenderAccountId;
  final int principal;
  final int outstanding;
  final int interestRateBps;
  final int dueDay;
  final int lastAccruedDay;
  final int interestRemainder;

  WorldDebtRecord copyWith({int? outstanding, int? lastAccruedDay, int? interestRemainder}) => WorldDebtRecord(
    id: id, borrowerAccountId: borrowerAccountId, lenderAccountId: lenderAccountId,
    principal: principal, outstanding: outstanding ?? this.outstanding,
    interestRateBps: interestRateBps, dueDay: dueDay,
    lastAccruedDay: lastAccruedDay ?? this.lastAccruedDay,
    interestRemainder: interestRemainder ?? this.interestRemainder,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'borrowerAccountId': borrowerAccountId, 'lenderAccountId': lenderAccountId,
    'principal': principal, 'outstanding': outstanding, 'interestRateBps': interestRateBps,
    'dueDay': dueDay, 'lastAccruedDay': lastAccruedDay,
    'interestRemainder': interestRemainder,
  };

  factory WorldDebtRecord.fromJson(Map<String, dynamic> json) => WorldDebtRecord(
    id: json['id'] as String, borrowerAccountId: json['borrowerAccountId'] as String,
    lenderAccountId: json['lenderAccountId'] as String,
    principal: json['principal'] as int, outstanding: json['outstanding'] as int,
    interestRateBps: json['interestRateBps'] as int, dueDay: json['dueDay'] as int,
    lastAccruedDay: json['lastAccruedDay'] as int,
    interestRemainder: json['interestRemainder'] as int? ?? 0,
  );
}

class WorldLandLease {
  const WorldLandLease({
    required this.id,
    required this.parcelId,
    required this.ownerAccountId,
    required this.tenantAccountId,
    required this.rentPerPeriod,
    required this.periodDays,
    required this.nextDueDay,
    this.arrears = 0,
    this.active = true,
  });

  final String id;
  final String parcelId;
  final String ownerAccountId;
  final String tenantAccountId;
  final int rentPerPeriod;
  final int periodDays;
  final int nextDueDay;
  final int arrears;
  final bool active;

  WorldLandLease copyWith({int? nextDueDay, int? arrears, bool? active}) => WorldLandLease(
    id: id, parcelId: parcelId, ownerAccountId: ownerAccountId,
    tenantAccountId: tenantAccountId, rentPerPeriod: rentPerPeriod,
    periodDays: periodDays, nextDueDay: nextDueDay ?? this.nextDueDay,
    arrears: arrears ?? this.arrears, active: active ?? this.active,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'parcelId': parcelId, 'ownerAccountId': ownerAccountId,
    'tenantAccountId': tenantAccountId, 'rentPerPeriod': rentPerPeriod,
    'periodDays': periodDays, 'nextDueDay': nextDueDay,
    'arrears': arrears, 'active': active,
  };

  factory WorldLandLease.fromJson(Map<String, dynamic> json) => WorldLandLease(
    id: json['id'] as String, parcelId: json['parcelId'] as String,
    ownerAccountId: json['ownerAccountId'] as String,
    tenantAccountId: json['tenantAccountId'] as String,
    rentPerPeriod: json['rentPerPeriod'] as int,
    periodDays: json['periodDays'] as int, nextDueDay: json['nextDueDay'] as int,
    arrears: json['arrears'] as int? ?? 0, active: json['active'] as bool? ?? true,
  );
}

class WorldAccountEntry {
  const WorldAccountEntry({
    required this.id,
    required this.day,
    required this.accountId,
    required this.category,
    required this.cashDelta,
    required this.cashBalanceAfter,
    this.good,
    this.quantityDelta = 0,
    this.referenceId,
  });

  final String id;
  final int day;
  final String accountId;
  final String category;
  final int cashDelta;
  final int cashBalanceAfter;
  final String? good;
  final int quantityDelta;
  final String? referenceId;

  Map<String, Object?> toJson() => {
    'id': id, 'day': day, 'accountId': accountId, 'category': category,
    'cashDelta': cashDelta, 'cashBalanceAfter': cashBalanceAfter,
    'good': good, 'quantityDelta': quantityDelta, 'referenceId': referenceId,
  };

  factory WorldAccountEntry.fromJson(Map<String, dynamic> json) => WorldAccountEntry(
    id: json['id'] as String, day: json['day'] as int,
    accountId: json['accountId'] as String, category: json['category'] as String,
    cashDelta: json['cashDelta'] as int, cashBalanceAfter: json['cashBalanceAfter'] as int,
    good: json['good'] as String?, quantityDelta: json['quantityDelta'] as int? ?? 0,
    referenceId: json['referenceId'] as String?,
  );
}

class WorldFiscalEntry {
  const WorldFiscalEntry({
    required this.id,
    required this.day,
    required this.regionId,
    required this.category,
    required this.amount,
    required this.balanceAfter,
    this.referenceId,
  });

  final String id;
  final int day;
  final String regionId;
  final String category;
  /// Positive is revenue; negative is expenditure.
  final int amount;
  final int balanceAfter;
  final String? referenceId;

  Map<String, Object?> toJson() => {
    'id': id, 'day': day, 'regionId': regionId, 'category': category,
    'amount': amount, 'balanceAfter': balanceAfter, 'referenceId': referenceId,
  };

  factory WorldFiscalEntry.fromJson(Map<String, dynamic> json) => WorldFiscalEntry(
    id: json['id'] as String, day: json['day'] as int,
    regionId: json['regionId'] as String, category: json['category'] as String,
    amount: json['amount'] as int, balanceAfter: json['balanceAfter'] as int,
    referenceId: json['referenceId'] as String?,
  );
}

class WorldLandCustody {
  const WorldLandCustody({
    required this.parcelId,
    required this.ownerHouseholdId,
    required this.regionId,
    required this.status,
    required this.sinceDay,
    this.tenantHouseholdId,
  });

  final String parcelId;
  final String ownerHouseholdId;
  final String regionId;
  final String status;
  final int sinceDay;
  final String? tenantHouseholdId;

  WorldLandCustody copyWith({String? status, String? tenantHouseholdId}) => WorldLandCustody(
    parcelId: parcelId, ownerHouseholdId: ownerHouseholdId, regionId: regionId,
    status: status ?? this.status, sinceDay: sinceDay,
    tenantHouseholdId: tenantHouseholdId ?? this.tenantHouseholdId,
  );

  Map<String, Object?> toJson() => {
    'parcelId': parcelId, 'ownerHouseholdId': ownerHouseholdId,
    'regionId': regionId, 'status': status, 'sinceDay': sinceDay,
    'tenantHouseholdId': tenantHouseholdId,
  };

  factory WorldLandCustody.fromJson(Map<String, dynamic> json) => WorldLandCustody(
    parcelId: json['parcelId'] as String,
    ownerHouseholdId: json['ownerHouseholdId'] as String,
    regionId: json['regionId'] as String, status: json['status'] as String,
    sinceDay: json['sinceDay'] as int, tenantHouseholdId: json['tenantHouseholdId'] as String?,
  );
}

class WorldContractPenalty {
  const WorldContractPenalty({
    required this.id,
    required this.projectId,
    required this.contractorId,
    required this.regionId,
    required this.amount,
    required this.dueDay,
    this.paidAmount = 0,
  });

  final String id;
  final String projectId;
  final String contractorId;
  final String regionId;
  final int amount;
  final int dueDay;
  final int paidAmount;

  int get outstanding => amount - paidAmount;

  WorldContractPenalty copyWith({int? paidAmount}) => WorldContractPenalty(
    id: id, projectId: projectId, contractorId: contractorId,
    regionId: regionId, amount: amount, dueDay: dueDay,
    paidAmount: paidAmount ?? this.paidAmount,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'projectId': projectId, 'contractorId': contractorId,
    'regionId': regionId, 'amount': amount, 'dueDay': dueDay,
    'paidAmount': paidAmount,
  };

  factory WorldContractPenalty.fromJson(Map<String, dynamic> json) => WorldContractPenalty(
    id: json['id'] as String, projectId: json['projectId'] as String,
    contractorId: json['contractorId'] as String, regionId: json['regionId'] as String,
    amount: json['amount'] as int, dueDay: json['dueDay'] as int,
    paidAmount: json['paidAmount'] as int? ?? 0,
  );
}

class WorldEmploymentContract {
  const WorldEmploymentContract({
    required this.id,
    required this.personId,
    required this.employerId,
    required this.regionId,
    required this.wagePerDay,
    this.active = true,
    this.endedDay,
    this.employerAccountId,
    this.employeeAccountId,
    this.wageArrears = 0,
  });

  final String id;
  final String personId;
  final String employerId;
  final String regionId;
  final int wagePerDay;
  final bool active;
  final int? endedDay;
  final String? employerAccountId;
  final String? employeeAccountId;
  final int wageArrears;

  WorldEmploymentContract copyWith({int? wageArrears, bool? active, int? endedDay}) => WorldEmploymentContract(
    id: id, personId: personId, employerId: employerId, regionId: regionId,
    wagePerDay: wagePerDay, active: active ?? this.active,
    endedDay: endedDay ?? this.endedDay,
    employerAccountId: employerAccountId, employeeAccountId: employeeAccountId,
    wageArrears: wageArrears ?? this.wageArrears,
  );

  WorldEmploymentContract end(int day) => WorldEmploymentContract(
    id: id, personId: personId, employerId: employerId, regionId: regionId,
    wagePerDay: wagePerDay, active: false, endedDay: day,
    employerAccountId: employerAccountId, employeeAccountId: employeeAccountId,
    wageArrears: wageArrears,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'personId': personId, 'employerId': employerId,
    'regionId': regionId, 'wagePerDay': wagePerDay,
    'active': active, 'endedDay': endedDay,
    'employerAccountId': employerAccountId, 'employeeAccountId': employeeAccountId,
    'wageArrears': wageArrears,
  };

  factory WorldEmploymentContract.fromJson(Map<String, dynamic> json) => WorldEmploymentContract(
    id: json['id'] as String, personId: json['personId'] as String,
    employerId: json['employerId'] as String, regionId: json['regionId'] as String,
    wagePerDay: json['wagePerDay'] as int, active: json['active'] as bool? ?? true,
    endedDay: json['endedDay'] as int?,
    employerAccountId: json['employerAccountId'] as String?,
    employeeAccountId: json['employeeAccountId'] as String?,
    wageArrears: json['wageArrears'] as int? ?? 0,
  );
}

class WorldEconomyState {
  const WorldEconomyState({
    this.accounts = const [],
    this.orders = const [],
    this.debts = const [],
    this.leases = const [],
    this.accountEntries = const [],
    this.fiscalEntries = const [],
    this.landCustody = const [],
    this.employment = const [],
    this.contractPenalties = const [],
  });

  final List<WorldEconomicAccount> accounts;
  final List<WorldMarketOrder> orders;
  final List<WorldDebtRecord> debts;
  final List<WorldLandLease> leases;
  final List<WorldAccountEntry> accountEntries;
  final List<WorldFiscalEntry> fiscalEntries;
  final List<WorldLandCustody> landCustody;
  final List<WorldEmploymentContract> employment;
  final List<WorldContractPenalty> contractPenalties;

  WorldEconomyState copyWith({
    List<WorldEconomicAccount>? accounts,
    List<WorldMarketOrder>? orders,
    List<WorldDebtRecord>? debts,
    List<WorldLandLease>? leases,
    List<WorldAccountEntry>? accountEntries,
    List<WorldFiscalEntry>? fiscalEntries,
    List<WorldLandCustody>? landCustody,
    List<WorldEmploymentContract>? employment,
    List<WorldContractPenalty>? contractPenalties,
  }) => WorldEconomyState(
    accounts: accounts ?? this.accounts, orders: orders ?? this.orders,
    debts: debts ?? this.debts, leases: leases ?? this.leases,
    accountEntries: accountEntries ?? this.accountEntries,
    fiscalEntries: fiscalEntries ?? this.fiscalEntries,
    landCustody: landCustody ?? this.landCustody,
    employment: employment ?? this.employment,
    contractPenalties: contractPenalties ?? this.contractPenalties,
  );

  Map<String, Object?> toJson() => {
    'accounts': accounts.map((x) => x.toJson()).toList(),
    'orders': orders.map((x) => x.toJson()).toList(),
    'debts': debts.map((x) => x.toJson()).toList(),
    'leases': leases.map((x) => x.toJson()).toList(),
    'accountEntries': accountEntries.map((x) => x.toJson()).toList(),
    'fiscalEntries': fiscalEntries.map((x) => x.toJson()).toList(),
    'landCustody': landCustody.map((x) => x.toJson()).toList(),
    'employment': employment.map((x) => x.toJson()).toList(),
    'contractPenalties': contractPenalties.map((x) => x.toJson()).toList(),
  };

  factory WorldEconomyState.fromJson(Map<String, dynamic> json) => WorldEconomyState(
    accounts: (json['accounts'] as List? ?? const []).map((x) => WorldEconomicAccount.fromJson(x as Map<String, dynamic>)).toList(),
    orders: (json['orders'] as List? ?? const []).map((x) => WorldMarketOrder.fromJson(x as Map<String, dynamic>)).toList(),
    debts: (json['debts'] as List? ?? const []).map((x) => WorldDebtRecord.fromJson(x as Map<String, dynamic>)).toList(),
    leases: (json['leases'] as List? ?? const []).map((x) => WorldLandLease.fromJson(x as Map<String, dynamic>)).toList(),
    accountEntries: (json['accountEntries'] as List? ?? const []).map((x) => WorldAccountEntry.fromJson(x as Map<String, dynamic>)).toList(),
    fiscalEntries: (json['fiscalEntries'] as List? ?? const []).map((x) => WorldFiscalEntry.fromJson(x as Map<String, dynamic>)).toList(),
    landCustody: (json['landCustody'] as List? ?? const []).map((x) => WorldLandCustody.fromJson(x as Map<String, dynamic>)).toList(),
    employment: (json['employment'] as List? ?? const []).map((x) => WorldEmploymentContract.fromJson(x as Map<String, dynamic>)).toList(),
    contractPenalties: (json['contractPenalties'] as List? ?? const []).map((x) => WorldContractPenalty.fromJson(x as Map<String, dynamic>)).toList(),
  );
}

class WorldEconomyIntent {
  const WorldEconomyIntent({
    required this.action,
    required this.id,
    this.accountId,
    this.counterpartyAccountId,
    this.orderSide,
    this.good,
    this.quantity = 0,
    this.unitPrice = 0,
    this.debtId,
    this.principal = 0,
    this.interestRateBps = 0,
    this.dueDay = 0,
    this.parcelId,
    this.leaseId,
    this.rentPerPeriod = 0,
    this.periodDays = 30,
    this.personId,
    this.employerId,
    this.wagePerDay = 0,
    this.penaltyId,
  });

  final WorldEconomyAction action;
  final String id;
  final String? accountId;
  final String? counterpartyAccountId;
  final WorldOrderSide? orderSide;
  final String? good;
  final int quantity;
  final int unitPrice;
  final String? debtId;
  final int principal;
  final int interestRateBps;
  final int dueDay;
  final String? parcelId;
  final String? leaseId;
  final int rentPerPeriod;
  final int periodDays;
  final String? personId;
  final String? employerId;
  final int wagePerDay;
  final String? penaltyId;
}

class WorldEconomyResult {
  const WorldEconomyResult(this.state, this.summaries);
  final WorldEconomyState state;
  final List<String> summaries;
}

class WorldEconomyEngine {
  const WorldEconomyEngine();

  WorldEconomyState validate(WorldEconomyState state) {
    void unique(Iterable<String> ids, String label) {
      final seen = <String>{};
      for (final id in ids) {
        if (!seen.add(id)) throw StateError('$label编号重复：$id');
      }
    }
    unique(state.accounts.map((x) => x.id), '经济账户');
    unique(state.orders.map((x) => x.id), '市场订单');
    unique(state.debts.map((x) => x.id), '债务');
    unique(state.leases.map((x) => x.id), '土地租约');
    unique(state.employment.map((x) => x.id), '雇佣合同');
    unique(state.contractPenalties.map((x) => x.id), '工程违约赔偿');
    final activeEmployees = <String>{};
    for (final contract in state.employment.where((item) => item.active)) {
      if (!activeEmployees.add(contract.personId)) {
        throw StateError('同一人物不能同时存在多份有效雇佣合同：${contract.personId}');
      }
    }
    unique(state.accountEntries.map((x) => x.id), '账户流水');
    unique(state.fiscalEntries.map((x) => x.id), '财政流水');
    final accountIds = state.accounts.map((item) => item.id).toSet();
    for (final account in state.accounts) {
      if (account.cash < 0 || account.creditLimit < 0 ||
          account.inventory.values.any((amount) => amount < 0)) {
        throw StateError('经济账户余额或库存不能为负：${account.id}');
      }
      final latestEntry = state.accountEntries.where((entry) => entry.accountId == account.id).lastOrNull;
      if (latestEntry != null && latestEntry.cashBalanceAfter != account.cash) {
        throw StateError('经济账户流水与当前余额不一致：${account.id}');
      }
    }
    for (final order in state.orders) {
      if (!accountIds.contains(order.accountId)) throw StateError('市场订单关联账户不存在：${order.id}');
      if (order.quantity <= 0 || order.remaining < 0 || order.remaining > order.quantity ||
          order.unitPrice <= 0 || order.reservedCash < 0) {
        throw StateError('市场订单参数越界：${order.id}');
      }
    }
    for (final debt in state.debts) {
      if (!accountIds.contains(debt.borrowerAccountId) || !accountIds.contains(debt.lenderAccountId)) {
        throw StateError('债务关联账户不存在：${debt.id}');
      }
      if (debt.interestRemainder < 0 || debt.interestRemainder >= 3650000 || debt.principal <= 0 || debt.outstanding < 0 || debt.interestRateBps < 0) {
        throw StateError('债务参数越界：${debt.id}');
      }
    }
    for (final lease in state.leases) {
      if (!accountIds.contains(lease.ownerAccountId) || !accountIds.contains(lease.tenantAccountId)) {
        throw StateError('土地租约关联账户不存在：${lease.id}');
      }
    }
    for (final contract in state.employment) {
      if ((contract.employerAccountId != null && !accountIds.contains(contract.employerAccountId)) ||
          (contract.employeeAccountId != null && !accountIds.contains(contract.employeeAccountId)) ||
          contract.wageArrears < 0) {
        throw StateError('雇佣合同账户或欠薪数据无效：${contract.id}');
      }
    }
    for (final penalty in state.contractPenalties) {
      if (penalty.amount <= 0 || penalty.paidAmount < 0 || penalty.paidAmount > penalty.amount) {
        throw StateError('工程违约赔偿金额越界：${penalty.id}');
      }
    }
    for (final lease in state.leases) {
      if (lease.rentPerPeriod < 0 || lease.periodDays <= 0 || lease.arrears < 0) {
        throw StateError('地租参数越界：${lease.id}');
      }
    }
    return state;
  }

  WorldEconomyResult apply({
    required WorldEconomyState initial,
    required WorldEconomyIntent intent,
    required int day,
  }) {
    validate(initial);
    final accounts = initial.accounts.toList();
    final orders = initial.orders.toList();
    final debts = initial.debts.toList();
    final leases = initial.leases.toList();
    final employment = initial.employment.toList();
    final contractPenalties = initial.contractPenalties.toList();
    final entries = initial.accountEntries.toList();
    final summaries = <String>[];

    int accountIndex(String? id) => accounts.indexWhere((item) => item.id == id);
    WorldEconomicAccount account(String? id) {
      final index = accountIndex(id);
      if (index < 0) throw StateError('经济账户不存在：$id');
      return accounts[index];
    }
    void updateAccount(WorldEconomicAccount value) {
      accounts[accountIndex(value.id)] = value;
    }
    void cashEntry(WorldEconomicAccount updated, int delta, String category, String reference) {
      entries.add(WorldAccountEntry(
        id: '${intent.id}:cash:${entries.length}', day: day,
        accountId: updated.id, category: category, cashDelta: delta,
        cashBalanceAfter: updated.cash, referenceId: reference,
      ));
    }

    switch (intent.action) {
      case WorldEconomyAction.placeOrder:
        if (intent.good == null || intent.good!.trim().isEmpty ||
            intent.orderSide == null || intent.quantity <= 0 || intent.unitPrice <= 0) {
          throw StateError('市场订单缺少商品、方向、数量或价格');
        }
        if (orders.any((item) => item.id == intent.id)) throw StateError('市场订单编号已存在');
        final owner = account(intent.accountId);
        var reservedCash = 0;
        if (intent.orderSide == WorldOrderSide.buy) {
          reservedCash = intent.quantity * intent.unitPrice;
          if (owner.cash < reservedCash) throw StateError('买单账户现金不足，不能冻结订单保证金');
          final updated = owner.copyWith(cash: owner.cash - reservedCash);
          updateAccount(updated);
          cashEntry(updated, -reservedCash, 'market_buy_reserve', intent.id);
        } else {
          final available = owner.inventory[intent.good] ?? 0;
          if (available < intent.quantity) throw StateError('卖单商品库存不足');
          final inventory = Map<String, int>.from(owner.inventory);
          inventory[intent.good!] = available - intent.quantity;
          final updated = owner.copyWith(inventory: inventory);
          updateAccount(updated);
          entries.add(WorldAccountEntry(
            id: '${intent.id}:goods:${entries.length}', day: day,
            accountId: owner.id, category: 'market_sell_reserve',
            cashDelta: 0, cashBalanceAfter: updated.cash, good: intent.good,
            quantityDelta: -intent.quantity, referenceId: intent.id,
          ));
        }
        orders.add(WorldMarketOrder(
          id: intent.id, regionId: owner.regionId, accountId: owner.id,
          good: intent.good!, side: intent.orderSide!, quantity: intent.quantity,
          remaining: intent.quantity, unitPrice: intent.unitPrice,
          placedDay: day, reservedCash: reservedCash,
        ));
        summaries.add('市场订单${intent.id}已登记并冻结对应资金或库存');
        break;
      case WorldEconomyAction.cancelOrder:
        final index = orders.indexWhere((item) => item.id == intent.id && item.isOpen);
        if (index < 0) throw StateError('待撤销市场订单不存在或已完成');
        final order = orders[index];
        final owner = account(order.accountId);
        if (order.side == WorldOrderSide.buy) {
          final updated = owner.copyWith(cash: owner.cash + order.reservedCash);
          updateAccount(updated);
          cashEntry(updated, order.reservedCash, 'market_buy_release', order.id);
        } else {
          final inventory = Map<String, int>.from(owner.inventory);
          inventory[order.good] = (inventory[order.good] ?? 0) + order.remaining;
          final updated = owner.copyWith(inventory: inventory);
          updateAccount(updated);
          entries.add(WorldAccountEntry(
            id: '${intent.id}:goods:${entries.length}', day: day,
            accountId: owner.id, category: 'market_sell_release',
            cashDelta: 0, cashBalanceAfter: updated.cash, good: order.good,
            quantityDelta: order.remaining, referenceId: order.id,
          ));
        }
        orders[index] = order.copyWith(remaining: 0, reservedCash: 0);
        summaries.add('市场订单${order.id}已撤销，未成交资产已释放');
        break;
      case WorldEconomyAction.issueCredit:
        if (intent.principal <= 0 || intent.interestRateBps < 0 ||
            intent.dueDay <= day || intent.debtId == null) {
          throw StateError('借贷合同参数无效');
        }
        if (debts.any((item) => item.id == intent.debtId)) throw StateError('债务编号已存在');
        final borrower = account(intent.accountId);
        final lender = account(intent.counterpartyAccountId);
        final existingDebt = debts.where((item) => item.borrowerAccountId == borrower.id)
            .fold<int>(0, (sum, item) => sum + item.outstanding);
        if (existingDebt + intent.principal > borrower.creditLimit) {
          throw StateError('借款将超过账户信用额度');
        }
        if (lender.cash < intent.principal) throw StateError('贷款方现金不足');
        final lenderAfter = lender.copyWith(cash: lender.cash - intent.principal);
        final borrowerAfter = borrower.copyWith(cash: borrower.cash + intent.principal);
        updateAccount(lenderAfter);
        updateAccount(borrowerAfter);
        cashEntry(lenderAfter, -intent.principal, 'credit_issued', intent.debtId!);
        cashEntry(borrowerAfter, intent.principal, 'credit_received', intent.debtId!);
        debts.add(WorldDebtRecord(
          id: intent.debtId!, borrowerAccountId: borrower.id,
          lenderAccountId: lender.id, principal: intent.principal,
          outstanding: intent.principal, interestRateBps: intent.interestRateBps,
          dueDay: intent.dueDay, lastAccruedDay: day,
        ));
        summaries.add('账户${borrower.id}获得贷款${intent.principal}，债务已登记');
        break;
      case WorldEconomyAction.repayDebt:
        final index = debts.indexWhere((item) => item.id == intent.debtId);
        if (index < 0) throw StateError('待偿还债务不存在');
        final debt = debts[index];
        final borrower = account(debt.borrowerAccountId);
        final lender = account(debt.lenderAccountId);
        final repayment = intent.principal <= 0 ? debt.outstanding : intent.principal;
        if (repayment > debt.outstanding || borrower.cash < repayment) {
          throw StateError('还款金额超过债务余额或借款账户现金不足');
        }
        final borrowerAfter = borrower.copyWith(cash: borrower.cash - repayment);
        final lenderAfter = lender.copyWith(cash: lender.cash + repayment);
        updateAccount(borrowerAfter);
        updateAccount(lenderAfter);
        cashEntry(borrowerAfter, -repayment, 'debt_repayment', debt.id);
        cashEntry(lenderAfter, repayment, 'debt_repayment_received', debt.id);
        debts[index] = debt.copyWith(outstanding: debt.outstanding - repayment);
        summaries.add('债务${debt.id}偿还$repayment，剩余${debt.outstanding - repayment}');
        break;
      case WorldEconomyAction.createLease:
        if (intent.parcelId == null || intent.leaseId == null ||
            intent.rentPerPeriod < 0 || intent.periodDays <= 0) {
          throw StateError('土地租约参数无效');
        }
        if (leases.any((item) => item.id == intent.leaseId || (item.parcelId == intent.parcelId && item.active))) {
          throw StateError('地块已有有效租约或租约编号重复');
        }
        final owner = account(intent.accountId);
        final tenant = account(intent.counterpartyAccountId);
        if (owner.id == tenant.id) {
          throw StateError('出租人与承租人必须是不同账户');
        }
        leases.add(WorldLandLease(
          id: intent.leaseId!, parcelId: intent.parcelId!,
          ownerAccountId: owner.id, tenantAccountId: tenant.id,
          rentPerPeriod: intent.rentPerPeriod, periodDays: intent.periodDays,
          nextDueDay: day + intent.periodDays,
        ));
        summaries.add('地块${intent.parcelId}已登记租约，租金按${intent.periodDays}日周期结算');
        break;
      case WorldEconomyAction.endLease:
        final index = leases.indexWhere((item) => item.id == intent.leaseId && item.active);
        if (index < 0) throw StateError('有效土地租约不存在');
        leases[index] = leases[index].copyWith(active: false);
        summaries.add('土地租约${intent.leaseId}已终止，历史欠租保留');
        break;
      case WorldEconomyAction.registerEmployment:
        if (intent.personId == null || intent.personId!.isEmpty ||
            intent.employerId == null || intent.employerId!.isEmpty || intent.wagePerDay < 0) {
          throw StateError('雇佣合同缺少人物、雇主或有效工资');
        }
        if (employment.any((item) => item.id == intent.id || (item.active && item.personId == intent.personId)) ) {
          throw StateError('雇佣合同编号重复或该人物已有有效雇佣关系');
        }
        final employer = account(intent.accountId);
        final employee = account(intent.counterpartyAccountId);
        if (employer.id == employee.id || employer.regionId != employee.regionId) {
          throw StateError('雇佣双方必须使用同地区的不同经济账户');
        }
        employment.add(WorldEmploymentContract(
          id: intent.id, personId: intent.personId!, employerId: intent.employerId!,
          regionId: employer.regionId, wagePerDay: intent.wagePerDay,
          employerAccountId: employer.id, employeeAccountId: employee.id,
        ));
        summaries.add('人物${intent.personId}已登记在${intent.employerId}任职，日薪${intent.wagePerDay}');
        break;
      case WorldEconomyAction.endEmployment:
        final index = employment.indexWhere((item) => item.id == intent.id && item.active);
        if (index < 0) throw StateError('有效雇佣合同不存在');
        employment[index] = employment[index].end(day);
        summaries.add('雇佣合同${intent.id}已终止');
        break;
      case WorldEconomyAction.payContractPenalty:
        final index = contractPenalties.indexWhere((item) => item.id == intent.penaltyId);
        if (index < 0) throw StateError('工程违约赔偿记录不存在');
        final penalty = contractPenalties[index];
        final payer = account(intent.accountId);
        if (payer.ownerId != penalty.contractorId) throw StateError('赔偿付款账户不属于违约承包方');
        final payment = intent.principal <= 0 ? penalty.outstanding : intent.principal;
        if (payment <= 0 || payment > penalty.outstanding || payer.cash < payment) {
          throw StateError('赔偿金额超过未结赔偿或承包方现金不足');
        }
        final payerAfter = payer.copyWith(cash: payer.cash - payment);
        updateAccount(payerAfter);
        cashEntry(payerAfter, -payment, 'construction_penalty_paid', penalty.id);
        contractPenalties[index] = penalty.copyWith(paidAmount: penalty.paidAmount + payment);
        summaries.add('承包方已支付工程违约赔偿$payment');
        break;
    }

    final next = initial.copyWith(
      accounts: accounts, orders: orders, debts: debts, leases: leases,
      accountEntries: entries, employment: employment,
      contractPenalties: contractPenalties,
    );
    validate(next);
    return WorldEconomyResult(next, List.unmodifiable(summaries));
  }

  WorldEconomyResult settleDay(WorldEconomyState initial, int day) {
    validate(initial);
    final accounts = initial.accounts.toList();
    final orders = initial.orders.toList();
    final debts = initial.debts.toList();
    final leases = initial.leases.toList();
    final employment = initial.employment.toList();
    final entries = initial.accountEntries.toList();
    final summaries = <String>[];

    int indexOfAccount(String id) => accounts.indexWhere((item) => item.id == id);
    WorldEconomicAccount getAccount(String id) {
      final index = indexOfAccount(id);
      if (index < 0) throw StateError('经济账户不存在：$id');
      return accounts[index];
    }
    void putAccount(WorldEconomicAccount value) => accounts[indexOfAccount(value.id)] = value;
    void addCashEntry(WorldEconomicAccount account, int delta, String category, String ref) {
      entries.add(WorldAccountEntry(
        id: 'economy:$day:cash:${entries.length}', day: day,
        accountId: account.id, category: category, cashDelta: delta,
        cashBalanceAfter: account.cash, referenceId: ref,
      ));
    }

    final openBuys = orders.where((x) => x.isOpen && x.side == WorldOrderSide.buy).toList()
      ..sort((a, b) => b.unitPrice.compareTo(a.unitPrice));
    for (var buyIndex = 0; buyIndex < openBuys.length; buyIndex++) {
      var buy = orders.firstWhere((x) => x.id == openBuys[buyIndex].id);
      if (!buy.isOpen) continue;
      final asks = orders.where((x) => x.isOpen && x.side == WorldOrderSide.sell &&
          x.regionId == buy.regionId && x.good == buy.good &&
          x.unitPrice <= buy.unitPrice && x.accountId != buy.accountId).toList()
        ..sort((a, b) {
          final price = a.unitPrice.compareTo(b.unitPrice);
          return price != 0 ? price : a.placedDay.compareTo(b.placedDay);
        });
      for (final askSnapshot in asks) {
        if (!buy.isOpen) break;
        var ask = orders.firstWhere((x) => x.id == askSnapshot.id);
        if (!ask.isOpen) continue;
        final quantity = buy.remaining < ask.remaining ? buy.remaining : ask.remaining;
        final tradePrice = ask.unitPrice;
        final buyer = getAccount(buy.accountId);
        final seller = getAccount(ask.accountId);
        final reservedSpend = buy.unitPrice * quantity;
        final actualSpend = tradePrice * quantity;
        final refund = reservedSpend - actualSpend;
        final buyerAfter = buyer.copyWith(
          cash: buyer.cash + refund,
          inventory: {
            ...buyer.inventory,
            buy.good: (buyer.inventory[buy.good] ?? 0) + quantity,
          },
        );
        final sellerAfter = seller.copyWith(cash: seller.cash + actualSpend);
        putAccount(buyerAfter);
        putAccount(sellerAfter);
        addCashEntry(buyerAfter, refund, 'market_price_refund', buy.id);
        addCashEntry(sellerAfter, actualSpend, 'market_sale_proceeds', ask.id);
        entries.add(WorldAccountEntry(
          id: 'economy:$day:goods:${entries.length}', day: day,
          accountId: buyer.id, category: 'market_purchase',
          cashDelta: 0, cashBalanceAfter: buyerAfter.cash,
          good: buy.good, quantityDelta: quantity, referenceId: ask.id,
        ));
        buy = buy.copyWith(
          remaining: buy.remaining - quantity,
          reservedCash: buy.reservedCash - reservedSpend,
        );
        ask = ask.copyWith(remaining: ask.remaining - quantity);
        orders[orders.indexWhere((x) => x.id == buy.id)] = buy;
        orders[orders.indexWhere((x) => x.id == ask.id)] = ask;
        summaries.add('市场成交：${buy.good} $quantity单位，成交价$tradePrice');
      }
    }

    for (var i = 0; i < orders.length; i++) {
      final order = orders[i];
      if (!order.isOpen || order.side != WorldOrderSide.buy) continue;
      final account = getAccount(order.accountId);
      final reserved = order.reservedCash;
      if (reserved > 0) {
        final updated = account.copyWith(cash: account.cash + reserved);
        putAccount(updated);
        addCashEntry(updated, reserved, 'market_buy_release', order.id);
      }
      orders[i] = order.copyWith(remaining: 0, reservedCash: 0);
      summaries.add('未成交买单${order.id}已到期，冻结资金退回');
    }
    for (var i = 0; i < orders.length; i++) {
      final order = orders[i];
      if (!order.isOpen || order.side != WorldOrderSide.sell) continue;
      final account = getAccount(order.accountId);
      final inventory = Map<String, int>.from(account.inventory);
      inventory[order.good] = (inventory[order.good] ?? 0) + order.remaining;
      final updated = account.copyWith(inventory: inventory);
      putAccount(updated);
      entries.add(WorldAccountEntry(
        id: 'economy:$day:goods:${entries.length}', day: day,
        accountId: account.id, category: 'market_sell_release',
        cashDelta: 0, cashBalanceAfter: updated.cash,
        good: order.good, quantityDelta: order.remaining, referenceId: order.id,
      ));
      orders[i] = order.copyWith(remaining: 0);
      summaries.add('未成交卖单${order.id}已到期，冻结库存退回');
    }

    for (var i = 0; i < debts.length; i++) {
      final debt = debts[i];
      if (debt.outstanding <= 0 || day <= debt.lastAccruedDay) continue;
      final interestNumerator = debt.outstanding * debt.interestRateBps + debt.interestRemainder;
      final interest = interestNumerator ~/ 3650000;
      debts[i] = debt.copyWith(
        outstanding: debt.outstanding + interest,
        lastAccruedDay: day,
        interestRemainder: interestNumerator % 3650000,
      );
      if (interest > 0) {
        final borrower = getAccount(debt.borrowerAccountId);
        entries.add(WorldAccountEntry(
          id: 'economy:$day:interest:${entries.length}', day: day,
          accountId: borrower.id, category: 'interest_accrued',
          cashDelta: 0, cashBalanceAfter: borrower.cash,
          good: 'credit_interest', quantityDelta: interest, referenceId: debt.id,
        ));
        summaries.add('债务${debt.id}计提利息$interest');
      }
    }

    for (var i = 0; i < leases.length; i++) {
      final lease = leases[i];
      if (!lease.active || day < lease.nextDueDay) continue;
      final tenant = getAccount(lease.tenantAccountId);
      final owner = getAccount(lease.ownerAccountId);
      final due = lease.rentPerPeriod + lease.arrears;
      if (tenant.cash >= due) {
        final tenantAfter = tenant.copyWith(cash: tenant.cash - due);
        final ownerAfter = owner.copyWith(cash: owner.cash + due);
        putAccount(tenantAfter);
        putAccount(ownerAfter);
        addCashEntry(tenantAfter, -due, 'land_rent_paid', lease.id);
        addCashEntry(ownerAfter, due, 'land_rent_received', lease.id);
        leases[i] = lease.copyWith(
          arrears: 0, nextDueDay: day + lease.periodDays,
        );
        summaries.add('租约${lease.id}结清地租$due');
      } else {
        leases[i] = lease.copyWith(
          arrears: due, nextDueDay: day + lease.periodDays,
        );
        entries.add(WorldAccountEntry(
          id: 'economy:$day:rent-arrears:${entries.length}', day: day,
          accountId: tenant.id, category: 'land_rent_arrears',
          cashDelta: 0, cashBalanceAfter: tenant.cash,
          good: 'rent_debt', quantityDelta: due, referenceId: lease.id,
        ));
        summaries.add('租约${lease.id}地租逾期，累计欠租$due');
      }
    }

    for (var i = 0; i < employment.length; i++) {
      final contract = employment[i];
      if (!contract.active || contract.wagePerDay <= 0 ||
          contract.employerAccountId == null || contract.employeeAccountId == null) {
        continue;
      }
      final employer = getAccount(contract.employerAccountId!);
      final employee = getAccount(contract.employeeAccountId!);
      final due = contract.wagePerDay + contract.wageArrears;
      if (employer.cash >= due) {
        final employerAfter = employer.copyWith(cash: employer.cash - due);
        final employeeAfter = employee.copyWith(cash: employee.cash + due);
        putAccount(employerAfter);
        putAccount(employeeAfter);
        addCashEntry(employerAfter, -due, 'payroll_paid', contract.id);
        addCashEntry(employeeAfter, due, 'wage_received', contract.id);
        employment[i] = contract.copyWith(wageArrears: 0);
        summaries.add('雇佣合同${contract.id}结算工资$due');
      } else {
        employment[i] = contract.copyWith(wageArrears: due);
        entries.add(WorldAccountEntry(
          id: 'economy:$day:payroll-arrears:${entries.length}', day: day,
          accountId: employer.id, category: 'payroll_arrears',
          cashDelta: 0, cashBalanceAfter: employer.cash,
          good: 'wage_debt', quantityDelta: due, referenceId: contract.id,
        ));
        summaries.add('雇佣合同${contract.id}工资逾期，累计欠薪$due');
      }
    }

    final next = initial.copyWith(
      accounts: accounts, orders: orders, debts: debts, leases: leases,
      accountEntries: entries, employment: employment,
    );
    validate(next);
    return WorldEconomyResult(next, List.unmodifiable(summaries));
  }

  WorldEconomyState recordFiscal({
    required WorldEconomyState state,
    required String id,
    required int day,
    required String regionId,
    required String category,
    required int amount,
    required int balanceAfter,
    String? referenceId,
  }) => state.copyWith(fiscalEntries: [
    ...state.fiscalEntries,
    WorldFiscalEntry(
      id: id, day: day, regionId: regionId, category: category,
      amount: amount, balanceAfter: balanceAfter, referenceId: referenceId,
    ),
  ]);
}
