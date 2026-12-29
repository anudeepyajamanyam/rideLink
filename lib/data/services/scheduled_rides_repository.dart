import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../domain/models/garage_item.dart';

/// PostgreSQL / FastAPI-backed scheduled trips repository.
/// Contains NO hardcoded sample rides in production.
abstract class ScheduledRidesRepository {
  Stream<List<ScheduledRide>> watchUpcomingRides();
  Future<String> createScheduledRide({
    required String title,
    required DateTime startTime,
    required String meetPoint,
    required String hostUid,
  });
  Future<void> toggleRsvp({
    required String rideId,
    required String uid,
    required bool isGoing,
  });
  String buildInviteLink({
    required String appDomain,
    required String rideId,
  });
}

class ApiScheduledRidesRepository implements ScheduledRidesRepository {
  ApiScheduledRidesRepository({
    required this.apiBaseUrl,
    required this.getAccessToken,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiBaseUrl;
  final String? Function() getAccessToken;
  final http.Client _client;
  final _controller = StreamController<List<ScheduledRide>>.broadcast();

  Map<String, String> _headers() {
    final token = getAccessToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  @override
  Stream<List<ScheduledRide>> watchUpcomingRides() {
    _refresh();
    return _controller.stream;
  }

  Future<void> _refresh() async {
    try {
      final resp = await _client.get(
        Uri.parse('$apiBaseUrl/v1/trips'),
        headers: _headers(),
      );
      if (resp.statusCode != 200) {
        _controller.add(const []);
        return;
      }
      final rows = jsonDecode(resp.body) as List;
      _controller.add(
        rows.map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          return ScheduledRide(
            id: m['id']?.toString() ?? '',
            title: m['title']?.toString() ?? 'Group Trip',
            startTime: DateTime.tryParse(m['start_time']?.toString() ?? '') ??
                DateTime.now(),
            meetPoint: m['start_point']?.toString() ?? '',
            rsvpCount: 1,
          );
        }).toList(),
      );
    } catch (_) {
      _controller.add(const []);
    }
  }

  @override
  Future<String> createScheduledRide({
    required String title,
    required DateTime startTime,
    required String meetPoint,
    required String hostUid,
  }) async {
    final resp = await _client.post(
      Uri.parse('$apiBaseUrl/v1/trips'),
      headers: _headers(),
      body: jsonEncode({
        'title': title.trim(),
        'start_time': startTime.toUtc().toIso8601String(),
        'start_point': meetPoint.trim(),
      }),
    );
    if (resp.statusCode != 201 && resp.statusCode != 200) {
      throw Exception('Failed to create trip (HTTP ${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    await _refresh();
    return data['id']?.toString() ?? '';
  }

  @override
  Future<void> toggleRsvp({
    required String rideId,
    required String uid,
    required bool isGoing,
  }) async {
    // Handled via room membership on FastAPI backend.
    await _refresh();
  }

  @override
  String buildInviteLink({
    required String appDomain,
    required String rideId,
  }) =>
      'https://$appDomain/join/$rideId';

  void dispose() {
    _controller.close();
    _client.close();
  }
}
