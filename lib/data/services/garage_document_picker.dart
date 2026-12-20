import 'dart:convert';
import 'package:flutter/services.dart';
import '../../core/security/secure_kv_store.dart';

class PickedEncryptedDocument {
  const PickedEncryptedDocument({
    required this.id,
    required this.fileName,
    required this.storageKey,
    required this.sizeBytes,
  });

  final String id;
  final String fileName;
  final String storageKey;
  final int sizeBytes;
}

/// Picks a document or photo via Android's native system picker
/// (`ACTION_OPEN_DOCUMENT`), stores its bytes encrypted with the Android
/// Keystore-backed AES-256-GCM key, and supports secure deletion.
class GarageDocumentPickerService {
  GarageDocumentPickerService({
    SecureKvStore? store,
    MethodChannel? channel,
  })  : _store = store ?? AndroidSecureKvStore(),
        _channel = channel ?? const MethodChannel('com.ridelink.ridelink/audio');

  final SecureKvStore _store;
  final MethodChannel _channel;

  Future<PickedEncryptedDocument?> pickAndEncryptDocument({
    required String docId,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickDocumentBytes',
      );
      if (result == null) return null;
      final fileName = result['fileName'] as String? ?? 'document';
      final b64 = result['bytesBase64'] as String? ?? '';
      if (b64.isEmpty) return null;
      final bytes = base64Decode(b64);
      return saveEncryptedBytes(
        docId: docId,
        fileName: fileName,
        bytes: bytes,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Encrypts raw document bytes into Keystore-backed storage.
  Future<PickedEncryptedDocument> saveEncryptedBytes({
    required String docId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final key = 'garage_doc_blob_$docId';
    await _store.write(key, base64Encode(bytes));
    return PickedEncryptedDocument(
      id: docId,
      fileName: fileName,
      storageKey: key,
      sizeBytes: bytes.length,
    );
  }

  /// Decrypts and returns raw bytes for in-app preview.
  Future<Uint8List?> readDecryptedBytes(String docId) async {
    final raw = await _store.read('garage_doc_blob_$docId');
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  /// Securely removes the encrypted document blob from device storage.
  Future<void> deleteEncryptedDocument(String docId) async {
    await _store.delete('garage_doc_blob_$docId');
  }
}
