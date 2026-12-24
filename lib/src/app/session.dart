import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Where the token is kept between runs. It opens the person's account, so use the phone's
/// own safe (Keychain, Keystore) and never the storage pages are cached in.
abstract class PixavelVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

/// Forgets everything when the app closes. For tests, and to begin with.
class MemoryVault implements PixavelVault {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  @override
  Future<void> clear() async => _value = null;
}

/// Who is signed in, for an app whose pages sign people in.
///
/// `Action::signIn()` and `Action::signOut()` change it, and a 401 ends it. Give it to
/// your host, which sends [token] with each request, and to `PixavelApp.session`.
class PixavelSession extends ChangeNotifier {
  PixavelSession._(this._vault, this._token, this._user);

  /// Reads what was kept from last time.
  static Future<PixavelSession> open(PixavelVault vault) async {
    try {
      final text = await vault.read();
      if (jsonDecode(text ?? 'null') case {'token': final String token, 'user': final String user}) {
        return PixavelSession._(vault, token, user);
      }
    } on Object {
      // A safe that cannot be opened any more, as after moving to another phone: the
      // person signs in again.
    }
    return PixavelSession._(vault, null, '');
  }

  final PixavelVault _vault;
  String? _token;
  String _user;
  Map<String, Object?> _given = const {};
  bool _isExpired = false;

  /// Null while nobody is signed in.
  String? get token => _token;

  /// Whose pages are shown, for `PixavelClient(user:)`; empty while nobody is signed in.
  String get user => _user;
  bool get isSignedIn => _token != null;

  /// The server ended it, and not the person.
  bool get isExpired => _isExpired;

  /// [shared] is written to `shared.…` for the pages that open now, such as the person's
  /// name.
  Future<void> signIn(String token, {String user = '', Map<String, Object?> shared = const {}}) async {
    _token = token;
    // Pages of a guest and of a person without an id must not be mixed up.
    _user = user.isEmpty ? 'me' : user;
    _given = shared;
    _isExpired = false;
    await _vault.write(jsonEncode({'token': token, 'user': _user}));
    notifyListeners();
  }

  /// Takes the token off this phone. Tell your server first, so that it is worth nothing
  /// anywhere: `Action::post('api/logout')->then(Action::signOut())`.
  Future<void> signOut({bool expired = false}) async {
    if (_token == null) return;
    _token = null;
    _user = '';
    _given = const {};
    _isExpired = expired;
    notifyListeners();
    await _vault.clear();
  }

  /// What signing in gave to `shared`, once.
  Map<String, Object?> takeGiven() {
    final given = _given;
    _given = const {};
    return given;
  }
}
