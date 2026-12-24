import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'host.dart';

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
  PixavelSession._(this._vault, this._token, this._user, [this._refresh, this._refreshUrl]);

  /// Reads what was kept from last time.
  static Future<PixavelSession> open(PixavelVault vault) async {
    try {
      final text = await vault.read();
      if (jsonDecode(text ?? 'null') case {'token': final String token, 'user': final String user} && final Map kept) {
        final refresh = kept['refresh'], url = kept['refresh_url'];
        return PixavelSession._(vault, token, user, refresh is String ? refresh : null, url is String ? url : null);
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
  String? _refresh, _refreshUrl;

  /// Changes whenever somebody signs in or out, so that a late answer about the one before
  /// does nothing to the one who is here now.
  Object _visit = Object();
  Future<UiResponse?>? _renewing;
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
  /// name. With a [refresh] token and the [refreshUrl] that takes it, a token that ran out
  /// is replaced without anybody noticing.
  Future<void> signIn(
    String token, {
    String user = '',
    Map<String, Object?> shared = const {},
    String? refresh,
    String? refreshUrl,
  }) async {
    _visit = Object();
    _renewing = null;
    _token = token;
    _refresh = refresh;
    _refreshUrl = refreshUrl;
    // Pages of a guest and of a person without an id must not be mixed up.
    _user = user.isEmpty ? 'me' : user;
    _given = shared;
    _isExpired = false;
    await _keep();
    notifyListeners();
  }

  Future<void> _keep() =>
      _vault.write(jsonEncode({'token': _token, 'user': _user, 'refresh': ?_refresh, 'refresh_url': ?_refreshUrl}));

  /// Sends a request with [ask], and once more with a new token if the server says that the
  /// old one ran out. When there is no new one, the session ends.
  Future<UiResponse> guard(PixavelHost host, Future<UiResponse> Function() ask) async {
    final visit = _visit, token = _token;
    final response = await ask();
    if (response.status != 401 || token == null || visit != _visit) return response;
    // Another request may have got the new token in the meantime.
    if (token == _token) {
      final failure = await (_renewing ??= _renew(host).whenComplete(() => _renewing = null));
      if (visit != _visit) return response;
      if (failure != null) {
        // Without a connection nobody knows whether the session is over, so it is not.
        if (_isPassing(failure.status)) return failure;
        await signOut(expired: true);
        return response;
      }
    }
    final renewed = _token, again = await ask();
    if (again.status == 401 && visit == _visit && renewed == _token) await signOut(expired: true);
    return again;
  }

  static bool _isPassing(int status) => status == 0 || status == 408 || status == 429 || status >= 500;

  /// Null when there is a new token, and otherwise why there is none.
  Future<UiResponse?> _renew(PixavelHost host) async {
    final visit = _visit, refresh = _refresh, url = _refreshUrl;
    if (refresh == null || url == null) return const UiResponse(401);
    final response = await host.request('POST', url, body: {'refresh_token': refresh});
    if (visit != _visit) return const UiResponse(401);
    if (!response.ok) return response;
    final body = switch (response.body) {
      {'data': final Map data} => data,
      final Map body => body,
      _ => const <Object?, Object?>{},
    };
    if (body case {'token': final String token} when token.isNotEmpty) {
      _token = token;
      if (body['refresh_token'] case final String next when next.isNotEmpty) _refresh = next;
      try {
        await _keep();
      } on Object catch (error, stack) {
        // It still works until the app is closed.
        reportError(error, stack);
      }
      return null;
    }
    return const UiResponse(401);
  }

  /// Takes the token off this phone. Tell your server first, so that it is worth nothing
  /// anywhere: `Action::post('api/logout')->then(Action::signOut())`.
  Future<void> signOut({bool expired = false}) async {
    if (_token == null) return;
    _visit = Object();
    _renewing = null;
    _token = _refresh = _refreshUrl = null;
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
