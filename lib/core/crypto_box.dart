import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

final _aead = Xchacha20.poly1305Aead();

/// Encrypts [plain] with the 32-byte group key. Output: nonce | ciphertext | mac.
Future<Uint8List> seal(List<int> groupKey, List<int> plain) async {
  final box = await _aead.encrypt(plain, secretKey: SecretKey(groupKey));
  return box.concatenation();
}

/// Reverses [seal]. Throws if the data was tampered with or the key is wrong.
Future<List<int>> open(List<int> groupKey, List<int> sealed) {
  final box = SecretBox.fromConcatenation(
    sealed,
    nonceLength: _aead.nonceLength,
    macLength: _aead.macAlgorithm.macLength,
  );
  return _aead.decrypt(box, secretKey: SecretKey(groupKey));
}
