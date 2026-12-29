import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/emergency_card_repository.dart';
import 'package:alongside/data/services/silent_sos_audio_service.dart';
import 'package:alongside/data/services/sos_service.dart';
import 'package:alongside/domain/models/emergency_card.dart';

void main() {
  group('Phase 1 real defaults & privacy', () {
    test('EncryptedEmergencyCardRepository persists via SecureKvStore', () async {
      final store = InMemorySecureKvStore();
      final repo = EncryptedEmergencyCardRepository(store: store);

      const card = EmergencyCard(
        fullName: 'Anudeep',
        bloodGroup: 'O+',
        allergies: 'Penicillin',
        contacts: [
          EmergencyContact(name: 'Priya', phone: '+919900112233'),
        ],
        shareOnSos: true,
      );

      await repo.saveCard(card);
      final loaded = await repo.loadCard();
      expect(loaded.fullName, 'Anudeep');
      expect(loaded.bloodGroup, 'O+');
      expect(loaded.contacts.first.phone, '+919900112233');

      await repo.deleteCard();
      final cleared = await repo.loadCard();
      expect(cleared.fullName, isEmpty);
      expect(cleared.contacts, isEmpty);
    });

    test('AndroidSosService in prod flavor uses sms composer fallback only',
        () async {
      Uri? launchedUri;
      final sos = AndroidSosService(
        allowNativeSms: false,
        uriLauncher: (uri) async {
          launchedUri = uri;
          return true;
        },
      );
      const card = EmergencyCard(
        fullName: 'Rider',
        contacts: [EmergencyContact(name: 'Home', phone: '9900112233')],
      );

      final result = await sos.sendSosAlert(
        riderName: 'Rider',
        lat: 12.9716,
        lng: 77.5946,
        card: card,
        silent: false,
      );

      expect(result.smsSentNatively, isFalse);
      expect(result.smsFallbackOpened, isTrue);
      expect(launchedUri?.scheme, anyOf('smsto', 'sms'));
      expect(launchedUri?.path, '9900112233');
    });

    test('SilentSosAudioService enforces explicit consent before recording',
        () async {
      final audio = NoOpSilentSosAudioService();
      final denied = await audio.startRecording(consentGranted: false);
      expect(denied, isNull);

      final allowed = await audio.startRecording(consentGranted: true);
      expect(allowed, isNotNull);
      expect(allowed, contains('silent_sos'));
    });
  });
}
