import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/data/repositories/ride_repository.dart';
import 'package:alongside/data/services/network_resilience_service.dart';
import 'package:alongside/data/services/webrtc_intercom_service.dart';
import 'package:alongside/domain/models/expense.dart';
import 'package:alongside/domain/use_cases/debt_simplifier.dart';
import 'package:alongside/main.dart';

void main() {
  group('DebtSimplifier', () {
    const simplifier = DebtSimplifier();

    test('computes net balances and minimizes transfers', () {
      final members = ['a', 'b', 'c', 'd'];
      final expenses = [
        Expense(
          id: '1',
          title: 'Breakfast',
          category: ExpenseCategory.food,
          amount: 1200,
          paidBy: 'a',
          splitAmong: members,
          createdBy: 'a',
          createdAt: DateTime(2026, 12, 18),
        ),
        Expense(
          id: '2',
          title: 'Toll',
          category: ExpenseCategory.tolls,
          amount: 400,
          paidBy: 'b',
          splitAmong: members,
          createdBy: 'b',
          createdAt: DateTime(2026, 12, 18),
        ),
      ];

      final net = simplifier.computeNetBalances(
        memberIds: members,
        expenses: expenses,
      );
      expect(net['a'], closeTo(800, 0.01));
      expect(net['b'], closeTo(0, 0.01));
      expect(net['c'], closeTo(-400, 0.01));
      expect(net['d'], closeTo(-400, 0.01));

      final transfers = simplifier.simplifyDebts(
        memberIds: members,
        expenses: expenses,
      );
      expect(transfers.length, 2);
      expect(transfers.every((t) => t.toUid == 'a'), isTrue);
      expect(transfers.fold<double>(0, (s, t) => s + t.amount), closeTo(800, 0.01));
    });

    test('settlements zero out remaining balances', () {
      final members = ['a', 'b'];
      final expenses = [
        Expense(
          id: '1',
          title: 'Fuel',
          category: ExpenseCategory.fuel,
          amount: 1000,
          paidBy: 'a',
          splitAmong: members,
          createdBy: 'a',
          createdAt: DateTime(2026, 12, 18),
        ),
        Expense(
          id: '2',
          title: 'Settlement',
          category: ExpenseCategory.settlement,
          amount: 500,
          paidBy: 'b',
          splitAmong: const ['a'],
          isSettlement: true,
          createdBy: 'b',
          createdAt: DateTime(2026, 12, 18),
        ),
      ];

      final transfers = simplifier.simplifyDebts(
        memberIds: members,
        expenses: expenses,
      );
      expect(transfers, isEmpty);
    });
  });

  test('NetworkResilienceService switches to low-bandwidth and local mesh', () {
    final service = NetworkResilienceService();
    service.setMode(NetworkMode.lowBandwidth);
    expect(service.signalQuality, SignalQuality.weak);
    expect(service.estimatedBitrateKbps, 10);

    service.setMode(NetworkMode.localMesh);
    expect(service.signalQuality, SignalQuality.offline);
    expect(service.estimatedBitrateKbps, 12);

    service.enqueueOfflineAction({'type': 'ping', 'text': 'Wait Up'});
    expect(service.pendingQueueCount, 1);
    final drained = service.drainOfflineQueue();
    expect(drained.length, 1);
    expect(service.pendingQueueCount, 0);
    service.dispose();
  });

  testWidgets('AlongsideApp renders Home, 5 tabs, and Intercom without Demo Mode', (tester) async {
    final repo = LocalRideRepository();
    final webrtc = WebRtcIntercomService();

    await tester.pumpWidget(
      AlongsideApp(rideRepository: repo, webrtcService: webrtc),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Demo Mode'), findsNothing);
    expect(find.text('Start Trip'), findsOneWidget);
    expect(find.text('Live Map'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Intercom'), findsWidgets);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);

    await tester.tap(find.text('Intercom').last);
    await tester.pumpAndSettle();

    expect(find.text('AUDIO ROUTE'), findsOneWidget);
    expect(find.text('NETWORK'), findsOneWidget);
    expect(find.text('Create Room'), findsOneWidget);
    expect(find.text('Join Code / Link'), findsOneWidget);
    expect(find.text('JOIN A ROOM'), findsOneWidget);
    expect(find.text('HOLD TO TALK'), findsNothing);
  });

  test('LocalRideRepository creates room and adds members manually', () async {
    final repo = LocalRideRepository();
    final group = await repo.createRideGroup(
      groupName: 'Weekend Twisties',
      riderName: 'Anudeep',
      bikeName: 'Duke 390',
      intercomBrand: 'Sena 50S',
    );
    expect(group.code.length, 6);

    await repo.addMemberManually(
      rideId: group.id,
      name: 'Riya',
      bikeName: 'Himalayan',
      intercomBrand: 'Cardo Edge',
    );
    final members = await repo.watchMembers(group.id).first;
    expect(members.length, 2);
    expect(members.last.displayName, 'Riya');
  });
}
