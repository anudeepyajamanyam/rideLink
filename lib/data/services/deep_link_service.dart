import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:share_plus/share_plus.dart';

abstract class DeepLinkService {
  Stream<String> get incomingRoomCodes;
  Future<String?> getInitialRoomCode();
  Future<void> shareRideInvite({
    required String rideName,
    required String roomCode,
  });
}

class AppLinksDeepLinkService implements DeepLinkService {
  AppLinksDeepLinkService({
    this.inviteBaseUrl = 'https://alongside-api-6n6b.onrender.com',
  });

  final String inviteBaseUrl;
  final AppLinks _appLinks = AppLinks();

  String? _extractRoomCode(Uri? uri) {
    if (uri == null) return null;
    final codeParam = uri.queryParameters['code'];
    if (codeParam != null && codeParam.trim().isNotEmpty) {
      return codeParam.trim().toUpperCase();
    }
    if (uri.pathSegments.isNotEmpty) {
      final last = uri.pathSegments.last.trim().toUpperCase();
      if (last.isNotEmpty && last != 'JOIN') return last;
    }
    return null;
  }

  @override
  Stream<String> get incomingRoomCodes {
    return _appLinks.uriLinkStream
        .map(_extractRoomCode)
        .where((code) => code != null)
        .cast<String>();
  }

  @override
  Future<String?> getInitialRoomCode() async {
    try {
      final uri = await _appLinks.getInitialLink();
      return _extractRoomCode(uri);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> shareRideInvite({
    required String rideName,
    required String roomCode,
  }) async {
    final base = inviteBaseUrl.trim().isNotEmpty
        ? inviteBaseUrl.replaceAll(RegExp(r'/$'), '')
        : 'https://alongside-api-6n6b.onrender.com';
    final link = '$base/join/$roomCode';
    final text =
        'Join "$rideName" on Alongside!\nRoom Code: $roomCode\nTap to join: $link';
    try {
      await Share.share(text, subject: 'Alongside Invite: $rideName');
    } catch (_) {
      // Safe no-op in headless widget tests.
    }
  }
}
