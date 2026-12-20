import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/models/emergency_card.dart';

class SosDispatchResult {
  const SosDispatchResult({
    required this.smsSentNatively,
    required this.smsFallbackOpened,
    required this.summary,
  });

  final bool smsSentNatively;
  final bool smsFallbackOpened;
  final String summary;
}

abstract class SosService {
  Future<SosDispatchResult> sendSosAlert({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
  });

  Future<bool> callEmergency112();
}

class AndroidSosService implements SosService {
  AndroidSosService({
    this.allowNativeSms = false,
    MethodChannel? channel,
    Future<bool> Function(Uri uri)? uriLauncher,
  })  : _channel = channel ?? const MethodChannel('app.alongside.mobile/audio'),
        _uriLauncher = uriLauncher ?? launchUrl;

  /// Only true for sideload APK builds; Play Store (`prod`) builds MUST use
  /// the `sms:` composer fallback to comply with SMS permission policies.
  final bool allowNativeSms;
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

  @override
  Future<SosDispatchResult> sendSosAlert({
    required String riderName,
    required double lat,
    required double lng,
    required EmergencyCard card,
    bool silent = false,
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

    if (phones.isEmpty) {
      return const SosDispatchResult(
        smsSentNatively: false,
        smsFallbackOpened: false,
        summary: 'SOS pinned to ride group (no emergency SMS contacts saved).',
      );
    }

    var nativeSent = false;
    if (allowNativeSms) {
      try {
        final smsStatus = await Permission.sms.request();
        if (smsStatus.isGranted) {
          nativeSent = await _channel.invokeMethod<bool>('sendEmergencySms', {
                'recipients': phones,
                'message': message,
              }) ??
              false;
        }
      } on PlatformException {
        nativeSent = false;
      } on MissingPluginException {
        nativeSent = false;
      }
    }

    if (nativeSent) {
      return SosDispatchResult(
        smsSentNatively: true,
        smsFallbackOpened: false,
        summary: 'SOS SMS sent to ${phones.length} emergency contact(s).',
      );
    }

    // Play-Store-safe fallback: open pre-filled SMS composer when not silent.
    var fallbackOpened = false;
    if (!silent) {
      final uri = Uri(
        scheme: 'sms',
        path: phones.first,
        queryParameters: {'body': message},
      );
      try {
        fallbackOpened = await _uriLauncher(uri);
      } catch (_) {
        fallbackOpened = false;
      }
    }

    return SosDispatchResult(
      smsSentNatively: false,
      smsFallbackOpened: fallbackOpened,
      summary: fallbackOpened
          ? 'Opened SMS composer for ${phones.first}.'
          : allowNativeSms
              ? 'SOS broadcast to group (grant SMS permission for auto-SMS).'
              : 'SOS broadcast to group (Play Store build uses SMS composer).',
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
  }) async {
    lastResult = SosDispatchResult(
      smsSentNatively: true,
      smsFallbackOpened: false,
      summary: 'Demo SOS sent (${card.contacts.length} contact(s), $lat, $lng)',
    );
    return lastResult!;
  }

  @override
  Future<bool> callEmergency112() async {
    called112 = true;
    return true;
  }
}
