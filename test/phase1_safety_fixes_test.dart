import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/check_in_service.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/safety_moderation_service.dart';
import 'package:alongside/data/services/silent_sos_audio_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';
import 'package:alongside/domain/use_cases/crash_detector.dart';
import 'package:alongside/ui/features/safety/emergency_card_sheet.dart';
import 'package:alongside/ui/features/safety/safety_centre_sheet.dart';
import 'package:alongside/ui/features/safety/safety_privacy_sheet.dart';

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

  group('Phase 1 — SOS Relay & Multi-Contact Dispatch (all 6 scenarios)', () {
    const oneContact = EmergencyCard(
      fullName: 'Anudeep',
      bloodGroup: 'O+',
      contacts: [
        EmergencyContact(
          name: 'Mom',
          phone: '+919876543210',
          email: 'mom@example.com',
        ),
      ],
    );
    const multiContacts = EmergencyCard(
      fullName: 'Anudeep',
      bloodGroup: 'O+',
      contacts: [
        EmergencyContact(
          name: 'Mom',
          phone: '+919876543210',
          email: 'mom@example.com',
        ),
        EmergencyContact(
          name: 'Friend',
          phone: '+919123456789',
          email: 'friend@example.com',
          relation: 'Friend',
        ),
      ],
    );

    test('Scenario 1: online relay sends room + email, SMS stub falls back to composer', () async {
      Uri? launched;
      final service = AndroidSosService(
        apiBaseUrl: 'https://api.example.com',
        getAccessToken: () => 'jwt-token',
        httpClient: MockClient((req) async {
          expect(req.url.path, '/v1/sos');
          expect(req.headers['Authorization'], 'Bearer jwt-token');
          return http.Response(
            jsonEncode({
              'ok': true,
              'channels': {
                'room_live': {
                  'status': 'sent',
                  'sent_to': ['2 connected room peer(s)'],
                  'detail': 'SOS sent live to 2 room member(s) in ABC123.',
                },
                'email': {
                  'status': 'sent',
                  'sent_to': ['mom@example.com'],
                  'detail': 'Email sent to 1 contact(s).',
                },
                'sms': {
                  'status': 'not_configured',
                  'failed_to': ['+919876543210'],
                  'detail': 'Automated SMS gateway is not configured on the server; use sms: composer fallback.',
                },
              },
            }),
            200,
          );
        }),
        uriLauncher: (uri) async {
          launched = uri;
          return true;
        },
      );

      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: oneContact,
        roomCode: 'ABC123',
      );
      // ignore: avoid_print
      print('SCENARIO_ONLINE: ${res.summary}');
      expect(res.smsFallbackOpened, isTrue);
      expect(launched?.scheme, 'smsto');
      expect(res.summary, contains('Sent —'));
      expect(res.summary, contains('Action needed —'));
      expect(res.summary, contains('Not sent —'));
    });

    test('Scenario 2: offline (network exception) falls back to sms: composer for all', () async {
      Uri? launched;
      final service = AndroidSosService(
        apiBaseUrl: 'https://api.example.com',
        getAccessToken: () => 'jwt-token',
        httpClient: MockClient((_) async => throw Exception('SocketException')),
        uriLauncher: (uri) async {
          launched = uri;
          return true;
        },
      );
      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: multiContacts,
        roomCode: 'ABC123',
      );
      // ignore: avoid_print
      print('SCENARIO_OFFLINE: ${res.summary}');
      expect(res.smsFallbackOpened, isTrue);
      expect(launched?.path, '+919876543210;+919123456789');
      expect(res.summary, contains('offline or timeout'));
      expect(res.summary, contains('Opened for 2 contact(s)'));
    });

    test('Scenario 3: relay HTTP 500 failure still opens composer fallback', () async {
      final service = AndroidSosService(
        apiBaseUrl: 'https://api.example.com',
        getAccessToken: () => 'jwt-token',
        httpClient: MockClient((_) async => http.Response('err', 500)),
        uriLauncher: (_) async => true,
      );
      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: oneContact,
      );
      // ignore: avoid_print
      print('SCENARIO_RELAY_FAIL: ${res.summary}');
      expect(res.smsFallbackOpened, isTrue);
      expect(res.summary, contains('HTTP 500'));
    });

    test('Scenario 4: no contacts does not open composer and reports honestly', () async {
      var launched = false;
      final service = AndroidSosService(
        apiBaseUrl: 'https://api.example.com',
        getAccessToken: () => 'jwt-token',
        httpClient: MockClient((_) async => http.Response(
              jsonEncode({
                'ok': true,
                'channels': {
                  'room_live': {'status': 'skipped', 'detail': 'No room.'},
                  'email': {'status': 'skipped', 'detail': 'No emails.'},
                  'sms': {'status': 'skipped', 'detail': 'No phones.'},
                },
              }),
              200,
            )),
        uriLauncher: (_) async {
          launched = true;
          return true;
        },
      );
      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: const EmergencyCard(),
      );
      // ignore: avoid_print
      print('SCENARIO_NO_CONTACTS: ${res.summary}');
      expect(launched, isFalse);
      expect(res.summary, contains('No emergency contacts'));
    });

    test('Scenario 5: single contact opens composer for that contact', () async {
      Uri? launched;
      final service = AndroidSosService(
        uriLauncher: (uri) async {
          launched = uri;
          return true;
        },
      );
      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: oneContact,
      );
      // ignore: avoid_print
      print('SCENARIO_ONE_CONTACT: ${res.summary}');
      expect(launched?.path, '+919876543210');
      expect(res.summary, contains('Opened for 1 contact(s)'));
    });

    test('Scenario 6: multiple contacts open composer targeting ALL contacts', () async {
      Uri? launched;
      final service = AndroidSosService(
        uriLauncher: (uri) async {
          launched = uri;
          return true;
        },
      );
      final res = await service.sendSosAlert(
        riderName: 'Anudeep',
        lat: 12.9716,
        lng: 77.5946,
        card: multiContacts,
      );
      // ignore: avoid_print
      print('SCENARIO_MULTI_CONTACTS: ${res.summary}');
      expect(launched?.path, '+919876543210;+919123456789');
      expect(res.summary, contains('+919876543210'));
      expect(res.summary, contains('+919123456789'));
    });
  });

  group('Phase 1 — EmergencyCard, Silent Audio, CheckIn, CrashDetector & TripShare', () {
    test('recordSilentAudioOnSos defaults to false separately from shareOnSos', () {
      const card = EmergencyCard(shareOnSos: true);
      expect(card.recordSilentAudioOnSos, isFalse);
      final restored = EmergencyCard.fromJsonString(card.toJsonString());
      expect(restored.recordSilentAudioOnSos, isFalse);
      expect(restored.shareOnSos, isTrue);
    });

    testWidgets('EmergencyCardSheet preserves multiple contacts and hides audio toggle when flag off', (tester) async {
      final repo = InMemoryEmergencyCardRepository();
      await repo.saveCard(const EmergencyCard(
        fullName: 'Anudeep',
        contacts: [
          EmergencyContact(name: 'Mom', phone: '+919876543210', email: 'mom@example.com'),
          EmergencyContact(name: 'Dad', phone: '+919111122222', email: 'dad@example.com'),
        ],
      ));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmergencyCardSheet(
              repository: repo,
              enableSilentSosAudio: false,
              silentSosAudioService: NoOpSilentSosAudioService(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Mom'), findsOneWidget);
      expect(find.textContaining('Dad'), findsOneWidget);
      expect(find.textContaining('Record ambient audio'), findsNothing);

      final saveBtn = find.text('Save Emergency Card');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      final saved = await repo.loadCard();
      expect(saved.contacts.length, 2);
      expect(saved.contacts[1].email, 'dad@example.com');
    });

    test('CheckInService restores persisted overdue state and calls shared escalation', () async {
      final kv = _MemKv();
      var escalated = false;
      final svc = CheckInService(
        sosService: DemoSosService(),
        store: kv,
        onEscalateSos: ({bool silent = true}) async {
          escalated = true;
          return const SosDispatchResult(
            smsSentNatively: false,
            smsFallbackOpened: false,
            summary: 'Escalated via shared SOS.',
          );
        },
      );
      await kv.write(
        'alongside_active_checkin_v1',
        jsonEncode(CheckInTimerState(
          deadline: DateTime.now().subtract(const Duration(minutes: 5)),
          destinationLabel: 'Nandi Hills',
          isActive: true,
        ).toJson()),
      );
      final restored = await svc.restorePersistedState();
      expect(escalated, isTrue);
      expect(restored?.escalated, isTrue);
      expect(svc.lastEscalationResult?.summary, 'Escalated via shared SOS.');
      svc.dispose();
    });

    test('CrashDetector rejects phone drop at 0 km/h and confirms 45 -> 0 km/h crash', () {
      final detector = CrashDetector();
      final t0 = DateTime(2026, 12, 29, 8, 0, 0);

      // False alarm: phone dropped while parked (0 km/h)
      detector.updateGpsSpeed(0);
      expect(detector.processSample(ImuSample(ax: 40, ay: 0, az: 0, gx: 0, gy: 0, gz: 0, timestamp: t0)), isFalse);
      expect(detector.processSample(ImuSample(ax: 0, ay: 0, az: 9.8, gx: 0, gy: 0, gz: 0, timestamp: t0.add(const Duration(seconds: 1)))), isFalse);
      expect(detector.processSample(ImuSample(ax: 0, ay: 0, az: 9.8, gx: 0, gy: 0, gz: 0, timestamp: t0.add(const Duration(seconds: 5)))), isFalse);

      // Real crash: 45 km/h impact -> 0 km/h stillness for >= 3s
      detector.reset();
      detector.updateGpsSpeed(45);
      expect(detector.processSample(ImuSample(ax: 40, ay: 0, az: 0, gx: 0, gy: 0, gz: 0, timestamp: t0)), isFalse);
      detector.updateGpsSpeed(0);
      expect(detector.processSample(ImuSample(ax: 0, ay: 0, az: 9.8, gx: 0, gy: 0, gz: 0, timestamp: t0.add(const Duration(seconds: 1)))), isFalse);
      expect(detector.processSample(ImuSample(ax: 0, ay: 0, az: 9.8, gx: 0, gy: 0, gz: 0, timestamp: t0.add(const Duration(seconds: 4)))), isTrue);
    });

    testWidgets('SafetyPrivacySheet disables Start Trip Share when unavailable', (tester) async {
      final checkIn = CheckInService(sosService: DemoSosService(), store: _MemKv());
      addTearDown(checkIn.dispose);
      final mod = SafetyModerationService();
      addTearDown(mod.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafetyPrivacySheet(
              tripShareService: UnavailableTripShareService(),
              checkInService: checkIn,
              moderationService: mod,
              emergencyCardRepository: InMemoryEmergencyCardRepository(),
              members: const [],
              currentLat: 12.97,
              currentLng: 77.59,
              onSilentLeave: () {},
              onDeleteAllData: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final btn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Trip Share Unavailable'),
      );
      expect(btn.onPressed, isNull);
    });
  });
}
