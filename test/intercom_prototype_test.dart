import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/ui/features/intercom/models/intercom_prototype_state.dart';
import 'package:alongside/ui/features/intercom/views/intercom_sheets.dart';

void main() {
  group('IntercomPrototypeController', () {
    test('guards Ride mode when no room exists and allows up to 3 rooms', () {
      final ctrl = IntercomPrototypeController();
      expect(ctrl.setMode(IntercomMode.ride, hasActiveRoom: false), isFalse);
      expect(ctrl.mode, IntercomMode.setup);

      expect(ctrl.addRoom(name: 'Sunday Nandi', code: 'RL-1001'), isTrue);
      expect(ctrl.addRoom(name: 'Leaders', code: 'RL-1002', type: IntercomRoomType.subChannel), isTrue);
      expect(ctrl.addRoom(name: 'Sweep', code: 'RL-1003', type: IntercomRoomType.subChannel), isTrue);
      expect(ctrl.addRoom(name: 'Overflow', code: 'RL-1004'), isFalse);
      expect(ctrl.rooms.length, 3);
      expect(ctrl.liveRoom?.name, 'Sweep');

      expect(ctrl.setMode(IntercomMode.ride, hasActiveRoom: true), isTrue);
      expect(ctrl.mode, IntercomMode.ride);
    });

    test('switching rooms auto-mutes mic for safety', () {
      final ctrl = IntercomPrototypeController();
      ctrl.addRoom(name: 'Room A', code: 'RL-1111');
      ctrl.addRoom(name: 'Room B', code: 'RL-2222');
      ctrl.setMutedInRide(false);

      expect(ctrl.switchRoom(0), isTrue);
      expect(ctrl.liveRoom?.name, 'Room A');
      expect(ctrl.isMutedInRide, isTrue);
    });

    test('priority talk is restricted to Leader role', () {
      final ctrl = IntercomPrototypeController();
      expect(ctrl.togglePriorityTalk(), isFalse);
      expect(ctrl.priorityTalk, isFalse);

      ctrl.setRole(IntercomRole.leader);
      expect(ctrl.togglePriorityTalk(), isTrue);
      expect(ctrl.priorityTalk, isTrue);

      ctrl.setRole(IntercomRole.sweep);
      expect(ctrl.priorityTalk, isFalse);
    });

    test('leaving last room returns to Setup mode', () {
      final ctrl = IntercomPrototypeController();
      ctrl.addRoom(name: 'Solo Test', code: 'RL-5555');
      ctrl.setMode(IntercomMode.ride, hasActiveRoom: true);
      ctrl.leaveLiveRoom();
      expect(ctrl.rooms, isEmpty);
      expect(ctrl.mode, IntercomMode.setup);
    });
  });

  testWidgets('RoomsSwitcherSheet displays Live and Standby rooms', (
    tester,
  ) async {
    int? switchedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomsSwitcherSheet(
            rooms: const [
              IntercomRoomSlot(
                id: '1',
                name: 'Sunday Ride',
                code: 'RL-1001',
                type: IntercomRoomType.rideRoom,
                isLive: true,
              ),
              IntercomRoomSlot(
                id: '2',
                name: 'Leaders',
                code: 'RL-2002',
                type: IntercomRoomType.subChannel,
                isLive: false,
              ),
            ],
            onSwitch: (i) => switchedIndex = i,
            onAddRoom: () {},
          ),
        ),
      ),
    );

    expect(find.text('Your rooms'), findsOneWidget);
    expect(find.text('Sunday Ride'), findsOneWidget);
    expect(find.text('Leaders'), findsOneWidget);
    await tester.tap(find.text('Go live'));
    expect(switchedIndex, 1);
  });
}
