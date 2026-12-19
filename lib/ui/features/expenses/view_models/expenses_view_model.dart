import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../../data/repositories/ride_repository.dart';
import '../../../../domain/models/expense.dart';
import '../../../../domain/models/ride_group.dart';
import '../../../../domain/models/rider.dart';
import '../../../../domain/use_cases/debt_simplifier.dart';

class ExpensesViewModel extends ChangeNotifier {
  ExpensesViewModel({
    required RideRepository rideRepository,
    DebtSimplifier debtSimplifier = const DebtSimplifier(),
  })  : _rideRepository = rideRepository,
        _debtSimplifier = debtSimplifier {
    _init();
  }

  final RideRepository _rideRepository;
  final DebtSimplifier _debtSimplifier;
  final _uuid = const Uuid();

  StreamSubscription<RideGroup?>? _groupSub;
  StreamSubscription<List<Rider>>? _membersSub;
  StreamSubscription<List<Expense>>? _expensesSub;

  RideGroup? _group;
  RideGroup? get group => _group;

  List<Rider> _members = const [];
  List<Rider> get members => _members;

  List<Expense> _expenses = const [];
  List<Expense> get expenses => _expenses;

  String get currentUserId => _rideRepository.currentUserId;

  double get totalGroupSpend => _expenses
      .where((e) => !e.isSettlement)
      .fold<double>(0.0, (sum, e) => sum + e.amount);

  Map<String, double> get netBalances {
    final ids = _members.map((m) => m.uid).toList();
    return _debtSimplifier.computeNetBalances(
      memberIds: ids,
      expenses: _expenses,
    );
  }

  List<DebtTransfer> get simplifiedTransfers {
    final ids = _members.map((m) => m.uid).toList();
    return _debtSimplifier.simplifyDebts(
      memberIds: ids,
      expenses: _expenses,
    );
  }

  String riderName(String uid) {
    return _members
            .where((m) => m.uid == uid)
            .map((m) => m.displayName)
            .firstOrNull ??
        uid;
  }

  void _init() {
    _groupSub = _rideRepository.watchCurrentGroup().listen((group) {
      _group = group;
      if (group != null) {
        _membersSub?.cancel();
        _expensesSub?.cancel();
        _membersSub = _rideRepository.watchMembers(group.id).listen((list) {
          _members = list;
          notifyListeners();
        });
        _expensesSub = _rideRepository.watchExpenses(group.id).listen((list) {
          _expenses = list;
          notifyListeners();
        });
      }
      notifyListeners();
    });
  }

  Future<void> addExpense({
    required String title,
    required ExpenseCategory category,
    required double amount,
    required String paidBy,
    required List<String> splitAmong,
  }) async {
    final currentGroup = _group;
    if (currentGroup == null || amount <= 0 || splitAmong.isEmpty) return;

    await _rideRepository.addExpense(
      currentGroup.id,
      Expense(
        id: _uuid.v4(),
        title: title,
        category: category,
        amount: amount,
        paidBy: paidBy,
        splitAmong: splitAmong,
        createdBy: _rideRepository.currentUserId,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> settleTransfer(DebtTransfer transfer) async {
    final currentGroup = _group;
    if (currentGroup == null) return;
    await _rideRepository.settleDebt(
      rideId: currentGroup.id,
      fromUid: transfer.fromUid,
      toUid: transfer.toUid,
      amount: transfer.amount,
      fromName: riderName(transfer.fromUid),
      toName: riderName(transfer.toUid),
    );
  }

  @override
  void dispose() {
    _groupSub?.cancel();
    _membersSub?.cancel();
    _expensesSub?.cancel();
    super.dispose();
  }
}
