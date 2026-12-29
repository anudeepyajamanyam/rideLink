import '../models/expense.dart';

/// Computes net balances and minimum-transfer debt settlements using exact
/// integer paise so rounding never drops or invents money.
class DebtSimplifier {
  const DebtSimplifier();

  /// Returns exact net balance in integer paise per member UID:
  /// positive = owed money by the group; negative = owes money to the group.
  Map<String, int> computeNetBalancesPaise({
    required List<String> memberIds,
    required List<Expense> expenses,
  }) {
    final balances = <String, int>{
      for (final uid in memberIds) uid: 0,
    };

    for (final expense in expenses) {
      if (!expense.amount.isFinite || expense.amount <= 0) continue;
      final totalPaise = expense.amountPaise;
      if (totalPaise <= 0) continue;

      if (expense.customShares.isNotEmpty) {
        final sumCustom = expense.customShares.values.fold<int>(
          0,
          (sum, v) => sum + (v.isFinite && v > 0 ? (v * 100).round() : 0),
        );
        // Reject invalid custom shares rather than corrupting net balances.
        if (expense.customShares.values.any((v) => !v.isFinite || v < 0) ||
            sumCustom != totalPaise) {
          continue;
        }
        balances[expense.paidBy] = (balances[expense.paidBy] ?? 0) + totalPaise;
        for (final entry in expense.customShares.entries) {
          final sharePaise = (entry.value * 100).round();
          balances[entry.key] = (balances[entry.key] ?? 0) - sharePaise;
        }
        continue;
      }

      final uniqueParticipants = expense.splitAmong.toSet().toList();
      if (uniqueParticipants.isEmpty) continue;

      balances[expense.paidBy] = (balances[expense.paidBy] ?? 0) + totalPaise;

      final base = totalPaise ~/ uniqueParticipants.length;
      final rem = totalPaise % uniqueParticipants.length;
      for (var i = 0; i < uniqueParticipants.length; i++) {
        final uid = uniqueParticipants[i];
        final sharePaise = base + (i < rem ? 1 : 0);
        balances[uid] = (balances[uid] ?? 0) - sharePaise;
      }
    }

    return balances;
  }

  /// Returns net balance in rupees (converted from exact integer paise).
  Map<String, double> computeNetBalances({
    required List<String> memberIds,
    required List<Expense> expenses,
  }) {
    final paise = computeNetBalancesPaise(
      memberIds: memberIds,
      expenses: expenses,
    );
    return {for (final e in paise.entries) e.key: e.value / 100.0};
  }

  /// Simplifies balances into the minimal list of [DebtTransfer]s using exact paise.
  List<DebtTransfer> simplifyDebts({
    required List<String> memberIds,
    required List<Expense> expenses,
  }) {
    final net = computeNetBalancesPaise(
      memberIds: memberIds,
      expenses: expenses,
    );

    final debtors = <MapEntry<String, int>>[];
    final creditors = <MapEntry<String, int>>[];

    for (final entry in net.entries) {
      if (entry.value < 0) {
        debtors.add(MapEntry(entry.key, -entry.value));
      } else if (entry.value > 0) {
        creditors.add(MapEntry(entry.key, entry.value));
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
      final settlePaise =
          debtor.value < creditor.value ? debtor.value : creditor.value;

      if (settlePaise > 0) {
        transfers.add(
          DebtTransfer(
            fromUid: debtor.key,
            toUid: creditor.key,
            amount: settlePaise / 100.0,
          ),
        );
      }

      final remDebt = debtor.value - settlePaise;
      final remCredit = creditor.value - settlePaise;

      if (remDebt == 0) {
        i++;
      } else {
        debtors[i] = MapEntry(debtor.key, remDebt);
      }

      if (remCredit == 0) {
        j++;
      } else {
        creditors[j] = MapEntry(creditor.key, remCredit);
      }
    }

    return transfers;
  }
}
