import 'dart:async';

import 'package:pixavel/pixavel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps pages and `shared` between runs, so that the app opens at once and offline.
class DiskCache implements PixavelCache {
  DiskCache(this._preferences);
  final SharedPreferences _preferences;

  @override
  String? read(String key) {
    final value = _preferences.get(key);
    return value is String ? value : null;
  }

  @override
  void write(String key, String value) => unawaited(_preferences.setString(key, value));

  @override
  void remove(String key) => unawaited(_preferences.remove(key));
}
