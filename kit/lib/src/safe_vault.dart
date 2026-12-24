import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pixavel/pixavel.dart';

/// Keeps the token in the phone's own safe: Keychain or Keystore.
class SafeVault implements PixavelVault {
  const SafeVault([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;

  static const _key = 'pixavel/session';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
