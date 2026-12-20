import 'package:shared_preferences/shared_preferences.dart';
import '../../core/security/secure_kv_store.dart';
import '../../domain/models/emergency_card.dart';

abstract class EmergencyCardRepository {
  Future<EmergencyCard> loadCard();
  Future<void> saveCard(EmergencyCard card);
  Future<void> deleteCard();
}

/// Production repository storing medical details, trusted contacts, and SOS
/// consent settings encrypted via Android Keystore (AES-256-GCM).
class EncryptedEmergencyCardRepository implements EmergencyCardRepository {
  EncryptedEmergencyCardRepository({SecureKvStore? store})
      : _store = store ?? AndroidSecureKvStore();

  static const _storageKey = 'alongside_emergency_card_enc_v2';
  static const _legacyPrefsKey = 'alongside_emergency_card_v1';
  final SecureKvStore _store;

  @override
  Future<EmergencyCard> loadCard() async {
    final raw = await _store.read(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return EmergencyCard.fromJsonString(raw);
      } catch (_) {
        return const EmergencyCard();
      }
    }

    // One-time migration from legacy SharedPreferences if present, then wipe plaintext.
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_legacyPrefsKey);
      if (legacy != null && legacy.isNotEmpty) {
        final card = EmergencyCard.fromJsonString(legacy);
        await _store.write(_storageKey, card.toJsonString());
        await prefs.remove(_legacyPrefsKey);
        return card;
      }
    } catch (_) {}
    return const EmergencyCard();
  }

  @override
  Future<void> saveCard(EmergencyCard card) async {
    await _store.write(_storageKey, card.toJsonString());
  }

  @override
  Future<void> deleteCard() async {
    await _store.delete(_storageKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyPrefsKey);
    } catch (_) {}
  }
}

/// Legacy plaintext repository kept solely for backwards compatibility in tests.
class LocalEmergencyCardRepository extends EncryptedEmergencyCardRepository {
  LocalEmergencyCardRepository({super.store});
}

class InMemoryEmergencyCardRepository implements EmergencyCardRepository {
  EmergencyCard _card = const EmergencyCard();

  @override
  Future<EmergencyCard> loadCard() async => _card;

  @override
  Future<void> saveCard(EmergencyCard card) async {
    _card = card;
  }

  @override
  Future<void> deleteCard() async {
    _card = const EmergencyCard();
  }
}
