import 'game_item.dart';

class InventoryEntry {
  const InventoryEntry({required this.item, required this.quantity});
  final GameItem item;
  final int quantity;
}

class InventoryChange {
  const InventoryChange({required this.itemId, required this.delta,
    required this.sourceType, required this.sourceId, this.note = ''});
  final String itemId;
  final int delta;
  final String sourceType;
  final String sourceId;
  final String note;
}

class InventoryPolicy {
  const InventoryPolicy._();
  static const maxQuantityPerItem = 999999999;
  static bool canApply(int current, int delta, int stackLimit) {
    final next = current + delta;
    return next >= 0 && next <= maxQuantityPerItem &&
        (delta <= 0 || next <= stackLimit * 100000);
  }
}
