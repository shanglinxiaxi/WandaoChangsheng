import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/world_economy.dart';
import 'package:wandao_changsheng/domain/society_construction.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/world_map.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';

void main() {
  const engine = WorldEconomyEngine();

  test('market order matching transfers cash and goods without creating value', () {
    var state = const WorldEconomyState(accounts: [
      WorldEconomicAccount(
        id: 'buyer', ownerId: 'merchant-a', regionId: 'river',
        cash: 1000,
      ),
      WorldEconomicAccount(
        id: 'seller', ownerId: 'merchant-b', regionId: 'river',
        inventory: {'grain': 10},
      ),
    ]);

    state = engine.apply(
      initial: state,
      day: 1,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.placeOrder, id: 'ask',
        accountId: 'seller', orderSide: WorldOrderSide.sell,
        good: 'grain', quantity: 5, unitPrice: 8,
      ),
    ).state;
    state = engine.apply(
      initial: state,
      day: 1,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.placeOrder, id: 'bid',
        accountId: 'buyer', orderSide: WorldOrderSide.buy,
        good: 'grain', quantity: 5, unitPrice: 10,
      ),
    ).state;

    final settled = engine.settleDay(state, 2).state;
    final buyer = settled.accounts.firstWhere((item) => item.id == 'buyer');
    final seller = settled.accounts.firstWhere((item) => item.id == 'seller');
    expect(buyer.cash, 960);
    expect(seller.cash, 40);
    expect(buyer.inventory['grain'], 5);
    expect(seller.inventory['grain'], 5);
    expect(settled.orders.every((item) => !item.isOpen), isTrue);
    expect(settled.accountEntries.length, greaterThanOrEqualTo(5));
  });

  test('credit accrues interest and repayments reduce the same debt record', () {
    var state = const WorldEconomyState(accounts: [
      WorldEconomicAccount(
        id: 'bank', ownerId: 'bank', regionId: 'river', cash: 1000,
      ),
      WorldEconomicAccount(
        id: 'borrower', ownerId: 'household-a', regionId: 'river',
        cash: 0, creditLimit: 200,
      ),
    ]);
    state = engine.apply(
      initial: state,
      day: 1,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.issueCredit, id: 'loan',
        accountId: 'borrower', counterpartyAccountId: 'bank',
        debtId: 'debt-1', principal: 100,
        interestRateBps: 3650, dueDay: 30,
      ),
    ).state;
    for (var day = 2; day <= 11; day++) {
      state = engine.settleDay(state, day).state;
    }
    expect(state.debts.single.outstanding, 101);

    state = engine.apply(
      initial: state,
      day: 11,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.repayDebt, id: 'repay',
        debtId: 'debt-1', principal: 50,
      ),
    ).state;
    expect(state.debts.single.outstanding, 51);
    expect(state.accounts.firstWhere((item) => item.id == 'bank').cash, 950);
    expect(state.accounts.firstWhere((item) => item.id == 'borrower').cash, 50);
  });

  test('land lease settles rent and carries arrears when tenant cannot pay', () {
    var state = const WorldEconomyState(accounts: [
      WorldEconomicAccount(
        id: 'landlord', ownerId: 'household-owner', regionId: 'old-region',
        cash: 0,
      ),
      WorldEconomicAccount(
        id: 'tenant', ownerId: 'household-tenant', regionId: 'river',
        cash: 10, creditLimit: 100,
      ),
      WorldEconomicAccount(
        id: 'bank', ownerId: 'bank', regionId: 'river', cash: 100,
      ),
    ]);
    state = engine.apply(
      initial: state,
      day: 1,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.createLease, id: 'lease-create',
        leaseId: 'lease-1', parcelId: 'field-1',
        accountId: 'landlord', counterpartyAccountId: 'tenant',
        rentPerPeriod: 20, periodDays: 10,
      ),
    ).state;

    state = engine.settleDay(state, 11).state;
    expect(state.leases.single.arrears, 20);
    expect(state.accounts.firstWhere((item) => item.id == 'landlord').cash, 0);

    state = engine.apply(
      initial: state,
      day: 11,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.issueCredit,
        id: 'rent-credit',
        accountId: 'tenant',
        counterpartyAccountId: 'bank',
        debtId: 'rent-loan',
        principal: 50,
        interestRateBps: 0,
        dueDay: 60,
      ),
    ).state;
    state = engine.settleDay(state, 21).state;
    expect(state.leases.single.arrears, 0);
    expect(state.accounts.firstWhere((item) => item.id == 'tenant').cash, 20);
    expect(state.accounts.firstWhere((item) => item.id == 'landlord').cash, 40);
  });

  test('economy state survives JSON round trip and rejects duplicate identities', () {
    const state = WorldEconomyState(accounts: [
      WorldEconomicAccount(id: 'a', ownerId: 'owner', regionId: 'river', cash: 12),
    ]);
    final restored = WorldEconomyState.fromJson(state.toJson());
    expect(restored.accounts.single.cash, 12);
    expect(() => engine.validate(const WorldEconomyState(accounts: [
      WorldEconomicAccount(id: 'a', ownerId: 'one', regionId: 'river'),
      WorldEconomicAccount(id: 'a', ownerId: 'two', regionId: 'river'),
    ])), throwsStateError);
  });

  test('central world transaction validates and records land lease', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      land: [
        WorldLandParcel(
          id: 'field-1', regionId: 'river', area: 2, quality: 70,
          ownerId: 'owner', use: WorldLandUse.farmland,
        ),
      ],
      economy: WorldEconomyState(accounts: [
        WorldEconomicAccount(
          id: 'owner-account', ownerId: 'owner', regionId: 'old-region',
        ),
        WorldEconomicAccount(
          id: 'tenant-account', ownerId: 'tenant', regionId: 'river', cash: 100,
        ),
      ]),
    );
    final result = const WorldTransactionEngine().execute(
      initial: initial,
      transactionId: 'lease-atomic',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'lease-create',
          type: WorldIntentType.manageEconomy,
          regionId: 'river',
          economyIntent: const WorldEconomyIntent(
            action: WorldEconomyAction.createLease,
            id: 'lease-create',
            leaseId: 'lease-1',
            parcelId: 'field-1',
            accountId: 'owner-account',
            counterpartyAccountId: 'tenant-account',
            rentPerPeriod: 20,
            periodDays: 30,
          ),
        ),
      ],
    ).state;

    expect(result.economy.leases.single.parcelId, 'field-1');
    expect(result.economy.landCustody.single.status, 'leased');
    expect(result.events.any((event) => event.type == 'economy_intent'), isTrue);
  });

  test('migration preserves land title and releases local employment ties', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(
            id: 'worker', name: '家庭成员', role: SocietyRole.farmer,
            regionId: 'river', householdId: 'family',
          ),
        ],
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', ownerId: 'family',
            population: 2, adultCount: 2, grain: 100, farmland: 1,
          ),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷', treasury: 100),
          SocietyRegion(id: 'harbor', name: '东港', treasury: 100),
        ],
      ),
      land: [
        WorldLandParcel(
          id: 'family-field', regionId: 'river', area: 1, quality: 65,
          ownerId: 'family', use: WorldLandUse.farmland,
        ),
        WorldLandParcel(
          id: 'leased-field', regionId: 'river', area: 1, quality: 60,
          ownerId: 'landlord', use: WorldLandUse.farmland,
        ),
      ],
      economy: WorldEconomyState(
        accounts: [
          WorldEconomicAccount(
            id: 'family-account', ownerId: 'family', regionId: 'river', cash: 100,
          ),
          WorldEconomicAccount(
            id: 'worker-account', ownerId: 'worker', regionId: 'river', cash: 20,
          ),
          WorldEconomicAccount(
            id: 'landlord-account', ownerId: 'landlord', regionId: 'river',
          ),
        ],
        leases: [
          WorldLandLease(
            id: 'family-lease', parcelId: 'leased-field',
            ownerAccountId: 'landlord-account', tenantAccountId: 'family-account',
            rentPerPeriod: 10, periodDays: 30, nextDueDay: 31, arrears: 5,
          ),
        ],
        employment: [
          WorldEmploymentContract(
            id: 'worker-job', personId: 'worker', employerId: 'farm',
            regionId: 'river', wagePerDay: 2,
          ),
        ],
      ),
      map: WorldMapState(
        nodes: [
          WorldMapNode(id: 'river-node', regionId: 'river', name: '河谷', x: 10, y: 50),
          WorldMapNode(id: 'harbor-node', regionId: 'harbor', name: '东港', x: 90, y: 50),
        ],
        routes: [
          WorldMapRoute(
            id: 'river-harbor', fromRegionId: 'river', toRegionId: 'harbor',
            distance: 1, roadLevel: 3,
          ),
        ],
      ),
    );
    const task = SocietyTask(
      id: 'family-migration',
      action: SocietyAction.migrate,
      actorIds: ['worker'],
      regionId: 'river',
      householdId: 'family',
      targetRegionId: 'harbor',
    );
    final result = const WorldTransactionEngine().execute(
      initial: initial,
      transactionId: 'migration-feedback',
      intents: [
        const WorldIntent(
          id: 'schedule-migration',
          type: WorldIntentType.scheduleSocietyTask,
          regionId: 'river',
          actorIds: ['worker'],
          societyTask: task,
        ),
      ],
    );

    expect(result.state.society.households.single.regionId, 'harbor');
    expect(result.state.society.people.single.regionId, 'harbor');
    expect(result.state.land.firstWhere((item) => item.id == 'family-field').ownerId, 'family');
    expect(result.state.economy.landCustody.firstWhere((item) => item.parcelId == 'family-field').status, 'unmanaged');
    expect(result.state.economy.landCustody.firstWhere((item) => item.parcelId == 'leased-field').status, 'available');
    expect(result.state.economy.leases.single.active, isFalse);
    expect(result.state.economy.debts.single.outstanding, 5);
    expect(result.state.economy.accounts.firstWhere((item) => item.id == 'family-account').regionId, 'harbor');
    expect(result.state.economy.accounts.firstWhere((item) => item.id == 'worker-account').regionId, 'harbor');
    expect(result.state.economy.accounts.firstWhere((item) => item.id == 'landlord-account').regionId, 'river');
    expect(result.state.economy.employment.single.active, isFalse);
    expect(result.summaries.any((item) => item.contains('待托管')), isTrue);
  });

  test('120-day integrated run preserves account cash and reconciles fiscal ledger', () {
    var state = const IntegratedWorldState(
      society: SocietyWorldState(
        day: 1,
        households: [
          SocietyHousehold(
            id: 'farm-family', regionId: 'river', ownerId: 'farm-family',
            population: 20, childCount: 4, adultCount: 14, elderCount: 2,
            grain: 10000, farmland: 5,
          ),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷', treasury: 1000)],
      ),
      land: [
        WorldLandParcel(
          id: 'farm-field', regionId: 'river', area: 5, quality: 75,
          ownerId: 'farm-family', use: WorldLandUse.farmland,
        ),
      ],
      buildings: [
        SocietyBuilding(
          id: 'public-granary', regionId: 'river',
          type: SocietyBuildingType.granary,
        ),
      ],
      health: [
        WorldHealthRecord(
          householdId: 'farm-family', diseaseBurden: 5,
          sanitation: 75, nutrition: 80,
        ),
      ],
      economy: WorldEconomyState(
        accounts: [
          WorldEconomicAccount(
            id: 'bank', ownerId: 'bank', regionId: 'river', cash: 1000,
          ),
          WorldEconomicAccount(
            id: 'tenant', ownerId: 'farm-family', regionId: 'river', cash: 500,
          ),
          WorldEconomicAccount(
            id: 'landlord', ownerId: 'landlord', regionId: 'river', cash: 0,
          ),
        ],
        debts: [
          WorldDebtRecord(
            id: 'farm-loan', borrowerAccountId: 'tenant',
            lenderAccountId: 'bank', principal: 100, outstanding: 100,
            interestRateBps: 3650, dueDay: 365, lastAccruedDay: 1,
          ),
        ],
        leases: [
          WorldLandLease(
            id: 'farm-rent', parcelId: 'farm-field',
            ownerAccountId: 'landlord', tenantAccountId: 'tenant',
            rentPerPeriod: 20, periodDays: 30, nextDueDay: 31,
          ),
        ],
      ),
    );
    const engine = WorldTransactionEngine();
    final initialCash = state.economy.accounts.fold<int>(0, (sum, item) => sum + item.cash);
    const initialTreasury = 1000;

    for (var day = 1; day <= 120; day++) {
      state = engine.execute(
        initial: state,
        transactionId: 'long-run-$day',
        intents: const [],
      ).state;
      expect(state.society.households.every((home) =>
          home.population >= 0 && home.grain >= 0 &&
          home.childCount >= 0 && home.adultCount >= 0 && home.elderCount >= 0), isTrue);
      expect(state.society.regions.every((region) =>
          region.treasury >= 0 && region.warehouse >= 0), isTrue);
      expect(state.economy.accounts.every((account) => account.cash >= 0), isTrue);
    }

    final finalCash = state.economy.accounts.fold<int>(0, (sum, item) => sum + item.cash);
    final fiscalDelta = state.economy.fiscalEntries
        .where((entry) => entry.regionId == 'river')
        .fold<int>(0, (sum, entry) => sum + entry.amount);
    expect(finalCash, initialCash);
    expect(state.society.regions.single.treasury, initialTreasury + fiscalDelta);
    expect(fiscalDelta, -4);
    expect(state.economy.fiscalEntries.any((entry) => entry.category == 'building_upkeep'), isTrue);
    expect(state.society.households.single.population, greaterThan(20));
    expect(state.society.households.single.grain, lessThan(10000));
    expect(state.society.households.single.population,
        state.society.households.single.childCount +
        state.society.households.single.adultCount +
        state.society.households.single.elderCount);
    expect(state.economy.debts.single.outstanding, greaterThanOrEqualTo(100));
    expect(state.society.day, 121);
  });


  test('delegated contract withholds acceptance payment and collects default compensation', () {
    final inspector = const SocietyPerson(
      id: 'inspector', name: '验收官', role: SocietyRole.official,
    ).allocateSkills({'engineering': 3, 'governance': 2});
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [inspector],
        households: const [
          SocietyHousehold(id: 'family', regionId: 'river', population: 40, grain: 100),
        ],
        regions: const [
          SocietyRegion(id: 'river', name: '河谷', treasury: 100),
        ],
      ),
      land: const [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 60,
          ownerId: 'player', use: WorldLandUse.wilderness,
          title: WorldLandTitle.crown,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
      contractors: const [
        WorldContractor(
          id: 'guild', regionId: 'river', name: '低信誉承包商',
          skills: {'construction': 3}, availableLabor: 6, reputation: 20,
        ),
      ],
      economy: const WorldEconomyState(accounts: [
        WorldEconomicAccount(
          id: 'guild-account', ownerId: 'guild', regionId: 'river', cash: 20,
        ),
      ]),
    );
    const engine = WorldTransactionEngine();
    final proposal = const WorldAutoPlanner().propose(
      initial, requesterId: 'player',
    ).single;
    final started = const WorldAutoPlanner().executeApproved(
      state: initial,
      transactionId: 'default-contract-start',
      proposals: [proposal],
      approvedPlanIds: {proposal.id},
    ).state;
    final advanced = engine.execute(
      initial: started,
      transactionId: 'default-contract-progress',
      advanceDay: false,
      intents: [
        for (var step = 0; step < 5; step++)
          WorldIntent(
            id: 'default-progress-$step',
            type: WorldIntentType.advanceConstruction,
            regionId: 'river',
            projectId: started.projects.single.id,
          ),
      ],
    ).state;
    expect(advanced.projects.single.contractPaid, 18);
    expect(advanced.society.regions.single.treasury, 82);

    final defaulted = engine.execute(
      initial: advanced,
      transactionId: 'default-contract-inspection',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'default-quality-check',
          type: WorldIntentType.commissionConstruction,
          regionId: 'river',
          projectId: advanced.projects.single.id,
          actorIds: const ['inspector'],
        ),
      ],
    ).state;
    expect(defaulted.projects.single.defaulted, isTrue);
    expect(defaulted.projects.single.rectificationRequired, isTrue);
    expect(defaulted.economy.contractPenalties.single.amount, 2);

    final rectified = engine.execute(
      initial: defaulted,
      transactionId: 'default-contract-rectification',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'rectify-quality',
          type: WorldIntentType.rectifyConstruction,
          regionId: 'river',
          projectId: defaulted.projects.single.id,
          actorIds: const ['inspector'],
        ),
      ],
    ).state;
    expect(rectified.projects.single.qualityScore, 70);
    expect(rectified.projects.single.rectificationRequired, isFalse);

    final compensated = engine.execute(
      initial: rectified,
      transactionId: 'default-contract-compensation',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'pay-contract-penalty',
          type: WorldIntentType.manageEconomy,
          regionId: 'river',
          economyIntent: WorldEconomyIntent(
            action: WorldEconomyAction.payContractPenalty,
            id: 'pay-penalty',
            accountId: 'guild-account',
            penaltyId: 'construction-penalty:${defaulted.projects.single.id}',
            principal: 2,
          ),
        ),
      ],
    ).state;
    expect(compensated.economy.contractPenalties.single.paidAmount, 2);
    expect(compensated.society.regions.single.treasury, 84);

    final completed = engine.execute(
      initial: compensated,
      transactionId: 'default-contract-acceptance',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'accept-rectified-contract',
          type: WorldIntentType.commissionConstruction,
          regionId: 'river',
          projectId: compensated.projects.single.id,
          actorIds: const ['inspector'],
        ),
      ],
    ).state;
    expect(completed.projects, isEmpty);
    expect(completed.buildings, hasLength(1));
    expect(completed.society.regions.single.treasury, 82);
    expect(completed.economy.accounts.single.cash, 18);
  });


  test('employment payroll settles wages and carries arrears without creating cash', () {
    var state = const WorldEconomyState(accounts: [
      WorldEconomicAccount(
        id: 'company-account', ownerId: 'company', regionId: 'river',
        cash: 15, creditLimit: 20,
      ),
      WorldEconomicAccount(
        id: 'worker-account', ownerId: 'worker', regionId: 'river', cash: 0,
      ),
      WorldEconomicAccount(
        id: 'bank-account', ownerId: 'bank', regionId: 'river', cash: 15,
      ),
    ]);
    state = engine.apply(
      initial: state,
      day: 1,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.registerEmployment,
        id: 'worker-contract',
        accountId: 'company-account',
        counterpartyAccountId: 'worker-account',
        personId: 'worker',
        employerId: 'company',
        wagePerDay: 10,
      ),
    ).state;
    state = engine.settleDay(state, 2).state;
    expect(state.employment.single.wageArrears, 0);
    expect(state.accounts.firstWhere((item) => item.id == 'company-account').cash, 5);
    expect(state.accounts.firstWhere((item) => item.id == 'worker-account').cash, 10);

    state = engine.settleDay(state, 3).state;
    expect(state.employment.single.wageArrears, 10);
    expect(state.accounts.firstWhere((item) => item.id == 'worker-account').cash, 10);

    state = engine.apply(
      initial: state,
      day: 3,
      intent: const WorldEconomyIntent(
        action: WorldEconomyAction.issueCredit,
        id: 'payroll-credit',
        accountId: 'company-account',
        counterpartyAccountId: 'bank-account',
        debtId: 'payroll-loan',
        principal: 15,
        interestRateBps: 0,
        dueDay: 30,
      ),
    ).state;
    state = engine.settleDay(state, 4).state;
    expect(state.employment.single.wageArrears, 0);
    expect(state.accounts.firstWhere((item) => item.id == 'company-account').cash, 0);
    expect(state.accounts.firstWhere((item) => item.id == 'worker-account').cash, 30);
  });


  test('employment intent and payroll settle inside the atomic world tick', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(
            id: 'worker', name: '工匠', role: SocietyRole.farmer,
            regionId: 'river',
          ),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      economy: WorldEconomyState(accounts: [
        WorldEconomicAccount(
          id: 'company-account', ownerId: 'company', regionId: 'river', cash: 100,
        ),
        WorldEconomicAccount(
          id: 'worker-account', ownerId: 'worker', regionId: 'river', cash: 0,
        ),
      ]),
    );
    final result = const WorldTransactionEngine().execute(
      initial: initial,
      transactionId: 'hire-and-pay',
      intents: [
        WorldIntent(
          id: 'hire-worker',
          type: WorldIntentType.manageEconomy,
          regionId: 'river',
          economyIntent: const WorldEconomyIntent(
            action: WorldEconomyAction.registerEmployment,
            id: 'employment-1',
            accountId: 'company-account',
            counterpartyAccountId: 'worker-account',
            personId: 'worker',
            employerId: 'company',
            wagePerDay: 10,
          ),
        ),
      ],
    ).state;
    expect(result.economy.employment.single.active, isTrue);
    expect(result.economy.accounts.firstWhere((item) => item.id == 'company-account').cash, 90);
    expect(result.economy.accounts.firstWhere((item) => item.id == 'worker-account').cash, 10);
  });

}
