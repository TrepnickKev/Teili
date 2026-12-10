import 'package:cryptography/cryptography.dart';

import 'bytes.dart';

final _ed25519 = Ed25519();

/// A person: an Ed25519 keypair created on the phone. The public key (hex)
/// is their member id in every group and the seed for their avatar.
class Identity {
  Identity._(this._keyPair, this.publicKeyHex, this.seed);

  final SimpleKeyPair _keyPair;
  final List<int> seed;

  /// Unique, stable member id. Also the avatar seed.
  final String publicKeyHex;

  static Future<Identity> generate() async {
    final seed = SecretKeyData.random(length: 32).bytes;
    return fromSeed(seed);
  }

  static Future<Identity> fromSeed(List<int> seed) async {
    final kp = await _ed25519.newKeyPairFromSeed(seed);
    final pk = await kp.extractPublicKey();
    return Identity._(kp, toHex(pk.bytes), List.unmodifiable(seed));
  }

  Future<String> sign(List<int> message) async {
    final sig = await _ed25519.sign(message, keyPair: _keyPair);
    return toHex(sig.bytes);
  }

  static Future<bool> verify(
    List<int> message, {
    required String signatureHex,
    required String publicKeyHex,
  }) async {
    try {
      return await _ed25519.verify(
        message,
        signature: Signature(
          fromHex(signatureHex),
          publicKey: SimplePublicKey(
            fromHex(publicKeyHex),
            type: KeyPairType.ed25519,
          ),
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
