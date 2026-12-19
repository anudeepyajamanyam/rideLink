enum ExpenseCategory {
  fuel('Fuel'),
  food('Food & Drinks'),
  tolls('Tolls & Parking'),
  stay('Stay & Camp'),
  repair('Repair / Gear'),
  settlement('Settlement');

  const ExpenseCategory(this.label);
  final String label;
}

class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.paidBy,
    required this.splitAmong,
    required this.createdBy,
    required this.createdAt,
    this.customShares = const {},
    this.isSettlement = false,
  });

  final String id;
  final String title;
  final ExpenseCategory category;
  final double amount;
  final String paidBy;
  final List<String> splitAmong;
  final Map<String, double> customShares;
  final bool isSettlement;
  final String createdBy;
  final DateTime createdAt;

  /// Returns how much [uid] owes for this expense.
  double shareFor(String uid) {
    if (customShares.isNotEmpty) {
      return customShares[uid] ?? 0.0;
    }
    if (splitAmong.isEmpty || !splitAmong.contains(uid)) return 0.0;
    return amount / splitAmong.length;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'category': category.name,
      'amount': amount,
      'paidBy': paidBy,
      'splitAmong': splitAmong,
      'customShares': customShares,
      'isSettlement': isSettlement,
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    final categoryName = map['category'] as String? ?? 'fuel';
    final category = ExpenseCategory.values.firstWhere(
      (e) => e.name == categoryName,
      orElse: () => ExpenseCategory.fuel,
    );
    final rawCustom = map['customShares'] as Map? ?? const {};
    final customShares = <String, double>{
      for (final entry in rawCustom.entries)
        entry.key.toString(): (entry.value as num).toDouble(),
    };
    return Expense(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Ride Expense',
      category: category,
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      paidBy: map['paidBy'] as String? ?? '',
      splitAmong: List<String>.from(map['splitAmong'] as List? ?? const []),
      customShares: customShares,
      isSettlement: map['isSettlement'] as bool? ?? false,
      createdBy: map['createdBy'] as String? ?? '',
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class DebtTransfer {
  const DebtTransfer({
    required this.fromUid,
    required this.toUid,
    required this.amount,
  });

  final String fromUid;
  final String toUid;
  final double amount;
}
