import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/bytes.dart';
import '../core/identity.dart';

/// Keeps the private key seed in the platform keystore. Losing it means
/// losing this member identity; Settings can move it to a new phone.
class IdentityStore {
  const IdentityStore([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;

  static const _seedKey = 'identity_seed_v1';
  static const _nameKey = 'display_name';
  static const _lightningKey = 'lightning_address';

  Future<Identity> loadOrCreate() async {
    final stored = await _storage.read(key: _seedKey);
    if (stored != null) return Identity.fromSeed(fromB64Url(stored));
    final id = await Identity.generate();
    await _storage.write(key: _seedKey, value: toB64Url(id.seed));
    return id;
  }

  /// Replaces the stored identity, for a new avatar at first setup or a
  /// move from an old phone.
  Future<void> save(Identity id) =>
      _storage.write(key: _seedKey, value: toB64Url(id.seed));

  Future<String?> displayName() => _storage.read(key: _nameKey);

  Future<void> setDisplayName(String name) =>
      _storage.write(key: _nameKey, value: name);

  Future<String?> lightningAddress() => _storage.read(key: _lightningKey);

  Future<void> setLightningAddress(String? address) => address == null
      ? _storage.delete(key: _lightningKey)
      : _storage.write(key: _lightningKey, value: address);
}
