/// Push notifications for an app made with pixavel_kit.
library;

import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:pixavel_kit/pixavel_kit.dart';

/// What comes in from outside: Firebase, or something of your own.
abstract class PushSource {
  /// Asks the person, once. False when they do not want any.
  Future<bool> ask();
  Future<String?> token();
  Stream<String> get newTokens;

  /// The `data` of a message that comes while the app is open.
  Stream<Map<String, dynamic>> get arrived;

  /// The `data` of a notification somebody tapped.
  Stream<Map<String, dynamic>> get tapped;

  /// The one that started the app, if it was one.
  Future<Map<String, dynamic>?> first();
}

/// Uses tokens. What Firebase has in their place, `register()`, fails until an app turns it
/// on in its Android and iOS settings, and tokens fail after that: such an app writes a
/// [PushSource] of its own.
class FirebasePush implements PushSource {
  final _firebase = FirebaseMessaging.instance;

  @override
  Future<bool> ask() async => (await _firebase.requestPermission()).authorizationStatus != AuthorizationStatus.denied;

  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _firebase.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get newTokens => _firebase.onTokenRefresh;

  @override
  Stream<Map<String, dynamic>> get arrived => FirebaseMessaging.onMessage.map((message) => message.data);

  @override
  Stream<Map<String, dynamic>> get tapped => FirebaseMessaging.onMessageOpenedApp.map((message) => message.data);

  @override
  Future<Map<String, dynamic>?> first() async => (await _firebase.getInitialMessage())?.data;
}

/// Tells the server where to reach whoever is signed in, and opens the page a notification
/// is about.
///
/// ```dart
/// await Firebase.initializeApp();
/// final kit = await PixavelKit.open('https://shop.example.com');
/// PixavelPush(kit).start();
/// runApp(kit.app());
/// ```
///
/// The server gets `POST api/devices` with `token` and `platform` once somebody has signed
/// in. In the `data` of a message, `page` is what a tap opens, and `params` is JSON for it.
class PixavelPush {
  PixavelPush(this.kit, {PushSource? source, this.path = 'api/devices', this.onArrived})
    : _source = source ?? FirebasePush();

  final PixavelKit kit;
  final String path;

  /// While the app is open, a phone shows nothing by itself. Say here what to do then.
  final void Function(Map<String, dynamic> data)? onArrived;

  final PushSource _source;
  final List<StreamSubscription<Object?>> _all = [];
  Map<String, dynamic>? _waiting;
  String? _sentFor;

  Future<void> start() async {
    kit.session.addListener(_somebody);
    _all.addAll([
      _source.newTokens.listen((_) {
        _sentFor = null;
        unawaited(_register());
      }),
      _source.tapped.listen(_open),
      _source.arrived.listen((data) => onArrived?.call(data)),
    ]);
    unawaited(_register());
    try {
      if (await _source.first() case final data?) _open(data);
    } on Object catch (error, stack) {
      _report(error, stack);
    }
  }

  void stop() {
    kit.session.removeListener(_somebody);
    for (final one in _all) {
      unawaited(one.cancel());
    }
    _all.clear();
  }

  void _somebody() {
    if (!kit.session.isSignedIn) {
      _sentFor = null;
      return;
    }
    unawaited(_register());
    if (_waiting case final data?) {
      _waiting = null;
      _open(data);
    }
  }

  /// Only for somebody who is signed in: before that, nobody knows why the app asks.
  Future<void> _register() async {
    final user = kit.session.user;
    if (!kit.session.isSignedIn || _sentFor == user) return;
    _sentFor = user;
    try {
      final token = await _source.ask() ? await _source.token() : null;
      // Somebody else by now, whose turn comes by itself.
      if (token == null || _sentFor != user || kit.session.user != user) return;
      final answer = await kit.host.send('POST', path, body: {'token': token, 'platform': defaultTargetPlatform.name});
      // It is tried again when the app starts, or when somebody signs in.
      if (!answer.ok && _sentFor == user) _sentFor = null;
    } on Object catch (error, stack) {
      if (_sentFor == user) _sentFor = null;
      _report(error, stack);
    }
  }

  void _open(Map<String, dynamic> data) {
    final page = data['page'];
    if (page is! String || page.isEmpty) return;
    // It opens once somebody has signed in.
    if (!kit.session.isSignedIn) {
      _waiting = data;
      return;
    }
    unawaited(_show(page, _params(data['params'])));
  }

  /// A tap that starts the app comes before there is anything to open a page over.
  Future<void> _show(String page, Map<String, dynamic> params) async {
    for (var i = 0; i < 100 && kit.navigatorKey.currentState == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    // The first frame decides what the home page is, and that would come out on top.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    kit.show(page, params);
  }

  /// Firebase carries only text, so what a page needs is JSON in it.
  static Map<String, dynamic> _params(Object? json) {
    try {
      return switch (json is String ? jsonDecode(json) : json) {
        final Map params => {for (final MapEntry(:key, :value) in params.entries) '$key': value},
        _ => const {},
      };
    } on FormatException {
      return const {};
    }
  }

  static void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'pixavel_push'));
}
