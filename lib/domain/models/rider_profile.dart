import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum RiderType {
  solo('Solo Explorer'),
  pillion('Pillion / Passenger'),
  packLead('Pack Lead'),
  sweep('Sweep / Tail'),
  commuter('Daily Commuter'),
  adventure('Adventure / Trail'),
  womenGroup('Women-Only Group');

  const RiderType(this.label);
  final String label;

  bool get isPillion => this == RiderType.pillion;
}

class RiderProfile {
  const RiderProfile({
    this.name = 'Rider',
    this.riderType = RiderType.solo,
    this.bikeMake = '',
    this.bikeModel = '',
    this.bikeImageUrl,
    this.preferredIntercom = '',
  });

  final String name;
  final RiderType riderType;
  final String bikeMake;
  final String bikeModel;
  final String? bikeImageUrl;
  final String preferredIntercom;

  String get fullBikeName {
    if (riderType.isPillion) {
      final parts = [bikeMake.trim(), bikeModel.trim()]
          .where((s) => s.isNotEmpty)
          .toList();
      return parts.isEmpty ? 'Pillion / Passenger' : parts.join(' ');
    }
    final parts = [bikeMake.trim(), bikeModel.trim()]
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'Motorcycle' : parts.join(' ');
  }

  RiderProfile copyWith({
    String? name,
    RiderType? riderType,
    String? bikeMake,
    String? bikeModel,
    String? bikeImageUrl,
    String? preferredIntercom,
  }) {
    return RiderProfile(
      name: name ?? this.name,
      riderType: riderType ?? this.riderType,
      bikeMake: bikeMake ?? this.bikeMake,
      bikeModel: bikeModel ?? this.bikeModel,
      bikeImageUrl: bikeImageUrl ?? this.bikeImageUrl,
      preferredIntercom: preferredIntercom ?? this.preferredIntercom,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'riderType': riderType.name,
        'bikeMake': bikeMake,
        'bikeModel': bikeModel,
        'bikeImageUrl': bikeImageUrl,
        'preferredIntercom': preferredIntercom,
      };

  factory RiderProfile.fromMap(Map<String, dynamic> map) {
    final rtName = map['riderType'] as String? ?? 'solo';
    return RiderProfile(
      name: map['name'] as String? ?? 'Rider',
      riderType: RiderType.values.firstWhere(
        (e) => e.name == rtName,
        orElse: () => RiderType.solo,
      ),
      bikeMake: map['bikeMake'] as String? ?? '',
      bikeModel: map['bikeModel'] as String? ?? '',
      bikeImageUrl: map['bikeImageUrl'] as String?,
      preferredIntercom: map['preferredIntercom'] as String? ?? '',
    );
  }
}

class RiderProfileRepository {
  static const _key = 'alongside_rider_profile_v1';

  Future<RiderProfile> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const RiderProfile();
      return RiderProfile.fromMap(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const RiderProfile();
    }
  }

  Future<void> save(RiderProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(profile.toMap()));
    } catch (_) {}
  }
}
