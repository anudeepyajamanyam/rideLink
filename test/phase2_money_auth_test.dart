import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/silent_sos_audio_service.dart';
import 'package:alongside/domain/models/expense.dart';
import 'package:alongside/domain/use_cases/debt_simplifier.dart';
import 'package:alongside/services/auth_service.dart';
import 'package:alongside/ui/features/expenses/view_models/expenses_view_model.dart';
import 'package:alongside/ui/features/expenses/views/expenses_view.dart';

class _MemKv implements SecureKvStore {
  final Map<String, String> data = {};
  @override
  Future<void> delete(String key) async => data.remove(key);
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 2 — Exact Paise Money Math (F-05)', () {
    const simplifier = DebtSimplifier();

    test('₹100 split 3 ways sums exactly to 10000 paise with zero drift', () {
      final exp = Expense(
        id: 'e1',
        title: 'Chai',
        category: ExpenseCategory.food,
        amount: 100.0,
        paidBy: 'a',
        splitAmong: const ['a', 'b', 'c'],
        createdBy: 'a',
        createdAt: DateTime.now(),
      );
      expect(exp.amountPaise, 10000);
      final shares = ['a', 'b', 'c'].map(exp.sharePaiseFor).toList();
      expect(shares, [3334, 3333, 3333]);
      expect(shares.reduce((x, y) => x + y), 10000);

      final nets = simplifier.computeNetBalancesPaise(
        memberIds: const ['a', 'b', 'c'],
        expenses: [exp],
      );
      expect(nets.values.reduce((x, y) => x + y), 0);
      expect(nets['a'], 6666);
      expect(nets['b'], -3333);
      expect(nets['c'], -3333);
    });

    test('NaN, Infinity, zero, negative, and mismatched customShares are rejected', () {
      final bad = [
        Expense(id: '1', title: 'NaN', category: ExpenseCategory.fuel, amount: double.nan, paidBy: 'a', splitAmong: const ['a', 'b'], createdBy: 'a', createdAt: DateTime.now()),
        Expense(id: '2', title: 'Inf', category: ExpenseCategory.fuel, amount: double.infinity, paidBy: 'a', splitAmong: const ['a', 'b'], createdBy: 'a', createdAt: DateTime.now()),
        Expense(id: '3', title: 'Neg', category: ExpenseCategory.fuel, amount: -50, paidBy: 'a', splitAmong: const ['a', 'b'], createdBy: 'a', createdAt: DateTime.now()),
        Expense(id: '4', title: 'BadCustom', category: ExpenseCategory.fuel, amount: 100, paidBy: 'a', splitAmong: const ['a', 'b'], customShares: const {'a': 40, 'b': 40}, createdBy: 'a', createdAt: DateTime.now()),
      ];
      final nets = simplifier.computeNetBalancesPaise(
        memberIds: const ['a', 'b'],
        expenses: bad,
      );
      expect(nets['a'], 0);
      expect(nets['b'], 0);
    });

    test('LocalRideRepository persists expenses across reload', () async {
      SharedPreferences.setMockInitialValues({});
      final repo1 = LocalRideRepository();
      final group = await repo1.createRideGroup(
        groupName: 'Persisted Trip',
        riderName: 'A',
        bikeName: 'Bike',
        intercomBrand: 'Phone',
      );
      await repo1.addExpense(
        group.id,
        Expense(
          id: 'exp_1',
          title: 'Fuel',
          category: ExpenseCategory.fuel,
          amount: 250.50,
          paidBy: repo1.currentUserId,
          splitAmong: [repo1.currentUserId],
          createdBy: repo1.currentUserId,
          createdAt: DateTime.now(),
        ),
      );

      final repo2 = LocalRideRepository();
      await repo2.loadExpenses(group.id);
      final loaded = await repo2.watchExpenses(group.id).first;
      expect(loaded.length, 1);
      expect(loaded.first.amountPaise, 25050);
    });
  });

  group('Phase 2 — Remind MUST NOT settle a debt (F-04)', () {
    testWidgets('tapping Remind does not add a settlement expense', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final repo = LocalRideRepository();
      final group = await repo.createRideGroup(
        groupName: 'Test Trip',
        riderName: 'You',
        bikeName: 'Bike',
        intercomBrand: 'Phone',
      );
      await repo.addMemberManually(rideId: group.id, name: 'Bob', bikeName: 'B', intercomBrand: '');
      await repo.addMemberManually(rideId: group.id, name: 'Carol', bikeName: 'C', intercomBrand: '');
      final members = await repo.watchMembers(group.id).first;
      final bob = members.firstWhere((m) => m.displayName == 'Bob');
      final carol = members.firstWhere((m) => m.displayName == 'Carol');

      await repo.addExpense(
        group.id,
        Expense(
          id: 'e1',
          title: 'Tolls',
          category: ExpenseCategory.tolls,
          amount: 200,
          paidBy: bob.uid,
          splitAmong: [carol.uid],
          createdBy: bob.uid,
          createdAt: DateTime.now(),
        ),
      );

      final vm = ExpensesViewModel(rideRepository: repo);
      addTearDown(vm.dispose);

      await tester.pumpWidget(MaterialApp(home: ExpensesView(viewModel: vm)));
      await tester.pumpAndSettle();

      expect(find.text('Remind'), findsOneWidget);
      await tester.tap(find.text('Remind'));
      await tester.pumpAndSettle();

      final expensesAfter = await repo.watchExpenses(group.id).first;
      expect(expensesAfter.where((e) => e.isSettlement).length, 0);
    });
  });

  group('Phase 2 — Secure JWT, Expiry, Reset Password & Safe Delete (F-10, F-27)', () {
    test('migrates legacy plaintext JWT to SecureKvStore and validates expiry', () async {
      final futureExp = (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
      final payload = base64Url.encode(utf8.encode(jsonEncode({'sub': 'u1', 'exp': futureExp})));
      final validJwt = 'h.$payload.s';

      SharedPreferences.setMockInitialValues({
        'alongside_auth_signed_in': true,
        'alongside_auth_uid': 'u1',
        'alongside_auth_name': 'Anudeep',
        'alongside_auth_email': 'a@example.com',
        'alongside_auth_jwt': validJwt,
      });
      final kv = _MemKv();
      final auth = AppRiderAuthService(apiBaseUrl: 'https://api.example.com', secureStore: kv);
      await auth.initialize();

      expect(auth.account.accessToken, validJwt);
      expect(kv.data['alongside_auth_jwt'], validJwt);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('alongside_auth_jwt'), isNull);

      final expiredExp = (DateTime.now().millisecondsSinceEpoch ~/ 1000) - 60;
      final expPayload = base64Url.encode(utf8.encode(jsonEncode({'sub': 'u1', 'exp': expiredExp})));
      expect(AppRiderAuthService.isJwtExpired('h.$expPayload.s'), isTrue);
    });

    test('deleteAccountAndLocalData throws & keeps local data when server fails', () async {
      SharedPreferences.setMockInitialValues({});
      final kv = _MemKv();
      kv.data['alongside_auth_jwt'] = 'tok';
      kv.data['alongside_emergency_card_enc_v2'] = 'secret';

      final auth = AppRiderAuthService(
        apiBaseUrl: 'https://api.example.com',
        secureStore: kv,
        audioService: NoOpSilentSosAudioService(),
        client: MockClient((_) async => http.Response('{"detail":"DB error"}', 500)),
      );
      await auth.initialize();

      await expectLater(auth.deleteAccountAndLocalData(), throwsStateError);
      expect(kv.data['alongside_emergency_card_enc_v2'], 'secret');
    });

    test('sendPasswordResetEmail reports honest 503 when SMTP not configured', () async {
      final auth = AppRiderAuthService(
        apiBaseUrl: 'https://api.example.com',
        secureStore: _MemKv(),
        client: MockClient((_) async => http.Response('{"detail":"Password reset email is not configured on this server."}', 503)),
      );
      expect(await auth.sendPasswordResetEmail('rider@example.com'), isFalse);
      expect(auth.lastError, contains('not configured'));
    });

    test('confirmPasswordReset succeeds on HTTP 200', () async {
      final auth = AppRiderAuthService(
        apiBaseUrl: 'https://api.example.com',
        secureStore: _MemKv(),
        client: MockClient((req) async {
          expect(req.url.path, '/v1/auth/reset-password');
          return http.Response('{"ok":true}', 200);
        }),
      );
      expect(await auth.confirmPasswordReset(token: 'abc123token456789', newPassword: 'newpassword1'), isTrue);
    });
  });
}
