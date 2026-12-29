import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/models/emergency_card.dart';

/// Explicit per-channel outcome so the UI never pretends an alert was sent
/// when it only opened a composer or failed.
enum SosChannelOutcome { sent, composerOpened, failed, notConfigured, skipped }

class SosChannelStatus {
  const SosChannelStatus({
    required this.channel,
    required this.outcome,
    required this.detail,
    this.recipients = const [],
  });

  final String channel;
  final SosChannelOutcome outcome;
  final String detail;
  final List<String> recipients;
}

class SosDispatchResult {
  const SosDispatchResult({
    required this.smsSentNatively,
    required this.smsFallbackOpened,
    required this.summary,
    this.channels = const [],
  });

  final bool smsSentNatively;
  final bool smsFallbackOpened;
  final String summary;
  final List<SosChannelStatus> channels;
}

abstract class SosService {
  Future<SosDispatchResult> sendSosAlert({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
    String roomCode = '',
    String tripId = '',
  });

  Future<bool> callEmergency112();
}

class AndroidSosService implements SosService {
  AndroidSosService({
    this.allowNativeSms = false,
    this.apiBaseUrl = '',
    this.getAccessToken,
    http.Client? httpClient,
    MethodChannel? channel,
    Future<bool> Function(Uri uri)? uriLauncher,
  })  : _httpClient = httpClient ?? http.Client(),
        _channel = channel ?? const MethodChannel('app.alongside.mobile/audio'),
        _uriLauncher = uriLauncher ?? launchUrl;

  /// Only true for sideload APK builds; Play Store (`prod`) builds MUST use
  /// the server relay + `sms:` composer fallback to comply with SMS policies.
  final bool allowNativeSms;
  final String apiBaseUrl;
  final String? Function()? getAccessToken;
  final http.Client _httpClient;
  final MethodChannel _channel;
  final Future<bool> Function(Uri uri) _uriLauncher;

  String buildSosMessage({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
  }) {
    final mapsUrl =
        'https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';
    final prefix = silent ? 'SILENT SOS' : 'SOS ALERT';
    final medical = card.toSosSummary();
    return '$prefix from $riderName via Alongside. Last location: $mapsUrl'
        '${medical.isNotEmpty ? ' | $medical' : ''}';
  }

  SosChannelOutcome _mapBackendStatus(String? status) {
    return switch (status) {
      'sent' => SosChannelOutcome.sent,
      'partial' => SosChannelOutcome.sent,
      'failed' => SosChannelOutcome.failed,
      'not_configured' => SosChannelOutcome.notConfigured,
      _ => SosChannelOutcome.skipped,
    };
  }

  String _formatSummary(List<SosChannelStatus> channels) {
    final sent = <String>[];
    final composer = <String>[];
    final failed = <String>[];
    for (final c in channels) {
      switch (c.outcome) {
        case SosChannelOutcome.sent:
          sent.add('${c.channel}: ${c.detail}');
          break;
        case SosChannelOutcome.composerOpened:
          composer.add('${c.channel}: ${c.detail}');
          break;
        case SosChannelOutcome.failed:
          failed.add('${c.channel}: ${c.detail}');
          break;
        case SosChannelOutcome.notConfigured:
          failed.add('${c.channel}: ${c.detail}');
          break;
        case SosChannelOutcome.skipped:
          break;
      }
    }
    final parts = <String>[
      if (sent.isNotEmpty) 'Sent — ${sent.join('; ')}',
      if (composer.isNotEmpty) 'Action needed — ${composer.join('; ')}',
      if (failed.isNotEmpty) 'Not sent — ${failed.join('; ')}',
    ];
    if (parts.isEmpty) {
      return 'No emergency contacts or active room configured. No alerts were sent.';
    }
    return parts.join(' | ');
  }

  @override
  Future<SosDispatchResult> sendSosAlert({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
    String roomCode = '',
    String tripId = '',
  }) async {
    final message = buildSosMessage(
      riderName: riderName,
      lat: lat,
      lng: lng,
      card: card,
      silent: silent,
    );
    final phones = card.contacts
        .map((c) => c.phone.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final channels = <SosChannelStatus>[];

    // 1. Try server-side SOS relay first (alerts room + SMTP email + SMS stub).
    final cleanBase = apiBaseUrl.trim().replaceAll(RegExp(r'/$'), '');
    final token = getAccessToken?.call() ?? '';
    var relaySucceededForSms = false;

    if (cleanBase.isNotEmpty && token.isNotEmpty) {
      try {
        final resp = await _httpClient
            .post(
              Uri.parse('$cleanBase/v1/sos'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'room_code': roomCode,
                'trip_id': tripId,
                'lat': lat,
                'lng': lng,
                'silent': silent,
                'medical_summary': card.toSosSummary(),
                'contacts': card.contacts
                    .map((c) => {
                          'name': c.name,
                          'phone': c.phone,
                          'email': c.email,
                        })
                    .toList(),
              }),
            )
            .timeout(const Duration(seconds: 10));

        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final rawChannels =
              Map<String, dynamic>.from(data['channels'] as Map? ?? const {});

          final roomMap = Map<String, dynamic>.from(
              rawChannels['room_live'] as Map? ?? const {});
          channels.add(SosChannelStatus(
            channel: 'Room',
            outcome: _mapBackendStatus(roomMap['status']?.toString()),
            detail: roomMap['detail']?.toString() ?? 'No room connected.',
            recipients: List<String>.from(roomMap['sent_to'] as List? ?? const []),
          ));

          final emailMap =
              Map<String, dynamic>.from(rawChannels['email'] as Map? ?? const {});
          channels.add(SosChannelStatus(
            channel: 'Email',
            outcome: _mapBackendStatus(emailMap['status']?.toString()),
            detail: emailMap['detail']?.toString() ?? 'No emails sent.',
            recipients:
                List<String>.from(emailMap['sent_to'] as List? ?? const []),
          ));

          final smsMap =
              Map<String, dynamic>.from(rawChannels['sms'] as Map? ?? const {});
          final smsOutcome = _mapBackendStatus(smsMap['status']?.toString());
          if (smsOutcome == SosChannelOutcome.sent) {
            relaySucceededForSms = true;
            channels.add(SosChannelStatus(
              channel: 'Server SMS',
              outcome: smsOutcome,
              detail: smsMap['detail']?.toString() ?? 'SMS sent via relay.',
              recipients:
                  List<String>.from(smsMap['sent_to'] as List? ?? const []),
            ));
          } else if (phones.isNotEmpty) {
            channels.add(SosChannelStatus(
              channel: 'Server SMS',
              outcome: smsOutcome,
              detail: smsMap['detail']?.toString() ??
                  'Automated SMS gateway not configured.',
            ));
          }
        } else {
          channels.add(SosChannelStatus(
            channel: 'Relay',
            outcome: SosChannelOutcome.failed,
            detail: 'Server relay returned HTTP ${resp.statusCode}.',
          ));
        }
      } catch (_) {
        channels.add(const SosChannelStatus(
          channel: 'Relay',
          outcome: SosChannelOutcome.failed,
          detail: 'Could not reach server relay (offline or timeout).',
        ));
      }
    } else if (cleanBase.isEmpty) {
      channels.add(const SosChannelStatus(
        channel: 'Relay',
        outcome: SosChannelOutcome.notConfigured,
        detail: 'API relay URL not configured.',
      ));
    } else {
      channels.add(const SosChannelStatus(
        channel: 'Relay',
        outcome: SosChannelOutcome.skipped,
        detail: 'Sign in required for server relay.',
      ));
    }

    // 2. Native SMS (sideload builds only when granted).
    var nativeSent = false;
    if (!relaySucceededForSms && allowNativeSms && phones.isNotEmpty) {
      try {
        final smsStatus = await Permission.sms.request();
        if (smsStatus.isGranted) {
          nativeSent = await _channel.invokeMethod<bool>('sendEmergencySms', {
                'recipients': phones,
                'message': message,
              }) ??
              false;
          if (nativeSent) {
            channels.add(SosChannelStatus(
              channel: 'SMS',
              outcome: SosChannelOutcome.sent,
              detail: 'Sent to ${phones.join(', ')}.',
              recipients: phones,
            ));
          }
        }
      } on PlatformException {
        nativeSent = false;
      } on MissingPluginException {
        nativeSent = false;
      }
    }

    // 3. Play-Store-safe fallback: always open pre-filled sms: composer for ALL
    // contacts whenever relay SMS did not send and native SMS did not send.
    var fallbackOpened = false;
    if (phones.isEmpty) {
      channels.add(const SosChannelStatus(
        channel: 'SMS',
        outcome: SosChannelOutcome.skipped,
        detail: 'No emergency phone contacts saved.',
      ));
    } else if (!relaySucceededForSms && !nativeSent) {
      final recipientsPath = phones.join(';');
      final uri = Uri(
        scheme: 'smsto',
        path: recipientsPath,
        queryParameters: {'body': message},
      );
      try {
        fallbackOpened = await _uriLauncher(uri);
        if (!fallbackOpened) {
          // Some OEM devices only handle `sms:` instead of `smsto:`.
          fallbackOpened = await _uriLauncher(
            Uri(
              scheme: 'sms',
              path: recipientsPath,
              queryParameters: {'body': message},
            ),
          );
        }
      } catch (_) {
        fallbackOpened = false;
      }

      channels.add(
        fallbackOpened
            ? SosChannelStatus(
                channel: 'SMS composer',
                outcome: SosChannelOutcome.composerOpened,
                detail:
                    'Opened for ${phones.length} contact(s) (${phones.join(', ')}) — tap Send to deliver.',
                recipients: phones,
              )
            : SosChannelStatus(
                channel: 'SMS composer',
                outcome: SosChannelOutcome.failed,
                detail: 'Could not open SMS app for ${phones.join(', ')}.',
              ),
      );
    }

    return SosDispatchResult(
      smsSentNatively: nativeSent,
      smsFallbackOpened: fallbackOpened,
      channels: List.unmodifiable(channels),
      summary: _formatSummary(channels),
    );
  }

  @override
  Future<bool> callEmergency112() async {
    final uri = Uri(scheme: 'tel', path: '112');
    try {
      return await _uriLauncher(uri);
    } catch (_) {
      return false;
    }
  }
}

class DemoSosService implements SosService {
  SosDispatchResult? lastResult;
  bool called112 = false;

  @override
  Future<SosDispatchResult> sendSosAlert({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
    String roomCode = '',
    String tripId = '',
  }) async {
    final phones = card.contacts
        .map((c) => c.phone.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    lastResult = SosDispatchResult(
      smsSentNatively: false,
      smsFallbackOpened: false,
      channels: [
        SosChannelStatus(
          channel: 'Demo',
          outcome: SosChannelOutcome.skipped,
          detail:
              'Demo mode: simulated SOS (${phones.length} contact(s), ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}). Nothing actually sent.',
          recipients: phones,
        ),
      ],
      summary:
          'Demo SOS simulated (${phones.length} contact(s)). Nothing actually sent.',
    );
    return lastResult!;
  }

  @override
  Future<bool> callEmergency112() async {
    called112 = true;
    return true;
  }
}
