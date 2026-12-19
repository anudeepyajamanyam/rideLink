import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/emergency_card.dart';

abstract class EmergencyCardRepository {
  Future<EmergencyCard> loadCard();
  Future<void> saveCard(EmergencyCard card);
  Future<void> deleteCard();
}

class LocalEmergencyCardRepository implements EmergencyCardRepository {
  static const _storageKey = 'ridelink_emergency_card_v1';

  @override
  Future<EmergencyCard> loadCard() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const EmergencyCard();
      return EmergencyCard.fromJsonString(raw);
    } catch (_) {
      return const EmergencyCard();
    }
  }

  @override
  Future<void> saveCard(EmergencyCard card) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, card.toJsonString());
    } catch (_) {
      // Ignore in widget tests without platform prefs if not mocked.
    }
  }

  @override
  Future<void> deleteCard() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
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
