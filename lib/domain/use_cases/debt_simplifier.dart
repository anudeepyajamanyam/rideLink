import '../models/expense.dart';

/// Computes net balances and minimum-transfer debt settlements (Splitwise-style).
class DebtSimplifier {
  const DebtSimplifier();

  /// Returns net balance per rider UID:
  /// positive = owed money by the group; negative = owes money to the group.
  Map<String, double> computeNetBalances({
    required List<String> memberIds,
    required List<Expense> expenses,
  }) {
    final balances = <String, double>{
      for (final uid in memberIds) uid: 0.0,
    };

    for (final expense in expenses) {
      if (expense.amount <= 0) continue;

      balances[expense.paidBy] = (balances[expense.paidBy] ?? 0.0) + expense.amount;

      final participants = expense.customShares.isNotEmpty
          ? expense.customShares.keys
          : expense.splitAmong;

      for (final uid in participants) {
        final share = expense.shareFor(uid);
        balances[uid] = (balances[uid] ?? 0.0) - share;
      }
    }

    return balances;
  }

  /// Simplifies balances into the minimal list of [DebtTransfer]s.
  List<DebtTransfer> simplifyDebts({
    required List<String> memberIds,
    required List<Expense> expenses,
  }) {
    final net = computeNetBalances(memberIds: memberIds, expenses: expenses);

    final debtors = <MapEntry<String, double>>[];
    final creditors = <MapEntry<String, double>>[];

    for (final entry in net.entries) {
      final rounded = (entry.value * 100).round() / 100.0;
      if (rounded < -0.01) {
        debtors.add(MapEntry(entry.key, -rounded));
      } else if (rounded > 0.01) {
        creditors.add(MapEntry(entry.key, rounded));
      }
    }

    debtors.sort((a, b) => b.value.compareTo(a.value));
    creditors.sort((a, b) => b.value.compareTo(a.value));

    final transfers = <DebtTransfer>[];
    var i = 0;
    var j = 0;

    while (i < debtors.length && j < creditors.length) {
      final debtor = debtors[i];
      final creditor = creditors[j];
      final settleAmount =
          debtor.value < creditor.value ? debtor.value : creditor.value;

      final cleanAmount = (settleAmount * 100).round() / 100.0;
      if (cleanAmount > 0.01) {
        transfers.add(
          DebtTransfer(
            fromUid: debtor.key,
            toUid: creditor.key,
            amount: cleanAmount,
          ),
        );
      }

      final remainingDebt = debtor.value - settleAmount;
      final remainingCredit = creditor.value - settleAmount;

      if (remainingDebt <= 0.01) {
        i++;
      } else {
        debtors[i] = MapEntry(debtor.key, remainingDebt);
      }

      if (remainingCredit <= 0.01) {
        j++;
      } else {
        creditors[j] = MapEntry(creditor.key, remainingCredit);
      }
    }

    return transfers;
  }
}
