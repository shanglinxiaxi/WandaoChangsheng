import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/world_economy.dart';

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
        interestRateBps: 365, dueDay: 30,
      ),
    ).state;
    state = engine.settleDay(state, 2).state;
    expect(state.debts.single.outstanding, 101);

    state = engine.apply(
      initial: state,
      day: 2,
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
        cash: 10,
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

    final fundedTenant = state.accounts
        .map((item) => item.id == 'tenant' ? item.copyWith(cash: 50) : item)
        .toList();
    state = state.copyWith(accounts: fundedTenant);
    state = engine.settleDay(state, 21).state;
    expect(state.leases.single.arrears, 0);
    expect(state.accounts.firstWhere((item) => item.id == 'tenant').cash, 10);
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
}
