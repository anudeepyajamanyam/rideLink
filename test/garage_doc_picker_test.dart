import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:alongside/core/security/secure_kv_store.dart';
import 'package:alongside/data/services/garage_document_picker.dart';

void main() {
  test('GarageDocumentPickerService encrypt/decrypt round-trip and secure delete',
      () async {
    final store = InMemorySecureKvStore();
    final service = GarageDocumentPickerService(store: store);

    final sampleBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4]);
    final saved = await service.saveEncryptedBytes(
      docId: 'rc_ka01',
      fileName: 'rc_front.png',
      bytes: sampleBytes,
    );

    expect(saved.fileName, 'rc_front.png');
    expect(saved.sizeBytes, sampleBytes.length);

    final decrypted = await service.readDecryptedBytes('rc_ka01');
    expect(decrypted, equals(sampleBytes));

    await service.deleteEncryptedDocument('rc_ka01');
    expect(await service.readDecryptedBytes('rc_ka01'), isNull);
  });
}
