import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pixavel/pixavel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'disk_cache.dart';
import 'kit_host.dart';
import 'safe_vault.dart';

/// Runs the app that [server] describes.
///
/// ```dart
/// void main() => runPixavel('https://shop.example.com');
/// ```
Future<void> runPixavel(String server) async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp((await PixavelKit.open(server)).app());
}

/// The parts of [runPixavel], for an app that wants to change some of them.
///
/// ```dart
/// final kit = await PixavelKit.open(server, host: (server, session) => MyHost(server, session: session));
/// runApp(kit.app(buildTheme: ...));
/// ```
class PixavelKit {
  PixavelKit._(this.host, this.session, this.cache, this.path);

  static const _known = 'pixavel/installed';

  static Future<PixavelKit> open(
    String server, {
    KitHost Function(Uri server, PixavelSession session)? host,
    PixavelVault vault = const SafeVault(),
    PixavelCache? cache,
    String path = 'api/pixavel',
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_known) != true) {
      // An iPhone keeps its safe when an app is deleted. Whoever installs it again, maybe
      // on a phone they were given, does not expect to be signed in.
      try {
        await vault.clear();
      } on Object catch (error) {
        debugPrint('Pixavel: the safe could not be cleared: $error');
      }
      await preferences.setBool(_known, true);
    }
    final session = await PixavelSession.open(vault);
    // Without the last slash, `resolve` would drop a folder such as `/shop`.
    final address = Uri.parse(server.endsWith('/') ? server : '$server/');
    return PixavelKit._(
      host?.call(address, session) ?? KitHost(address, session: session),
      session,
      cache ?? DiskCache(preferences),
      path,
    );
  }

  final KitHost host;
  final PixavelSession session;
  final PixavelCache cache;
  final String path;
  final navigatorKey = GlobalKey<NavigatorState>();

  Widget app({
    ThemeData Function(ThemeData theme)? buildTheme,
    Widget Function(BuildContext context, UiTabs tabs)? buildTabs,
    TransitionBuilder? builder,
  }) => PixavelApp.session(
    session: session,
    openClient: () => PixavelClient(host, cache: cache, path: path, user: session.user),
    navigatorKey: navigatorKey,
    buildTheme: buildTheme,
    buildTabs: buildTabs,
    builder: builder,
  );

  /// Opens a page from outside the app, as when somebody taps a notification:
  /// `kit.show('order', {'id': 7})`.
  void show(String page, [Map<String, dynamic> params = const {}]) {
    final context = navigatorKey.currentContext;
    if (context != null) unawaited(host.navigate(context, page, params));
  }
}
