import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
///
/// Maps, a scanner and such come in packages of their own: `plugins: const [PixavelScanner()]`.
Future<void> runPixavel(String server, {List<PixavelPlugin> plugins = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp((await PixavelKit.open(server, plugins: plugins)).app());
}

/// The parts of [runPixavel], for an app that wants to change some of them.
///
/// ```dart
/// final kit = await PixavelKit.open(server, host: (server, session) => MyHost(server, session: session));
/// runApp(kit.app(buildTheme: ...));
/// ```
class PixavelKit {
  PixavelKit._(this.host, this.session, this.cache, this.path, this.isPreview);

  static const _known = 'pixavel/installed', _language = 'pixavel/language';

  static Future<PixavelKit> open(
    String server, {
    KitHost Function(Uri server, PixavelSession session)? host,
    PixavelVault vault = const SafeVault(),
    PixavelCache? cache,
    List<PixavelPlugin> plugins = const [],
    bool isPreview = false,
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
    final ownHost = host?.call(address, session) ?? KitHost(address, session: session, plugins: plugins);
    final chosen = ownHost.chosenLanguage..value = preferences.getString(_language);
    chosen.addListener(() {
      final language = chosen.value;
      unawaited(language == null ? preferences.remove(_language) : preferences.setString(_language, language));
    });
    return PixavelKit._(ownHost, session, cache ?? DiskCache(preferences), path, isPreview);
  }

  final KitHost host;
  final PixavelSession session;
  final PixavelCache cache;
  final String path;

  /// See [PixavelClient.isPreview].
  final bool isPreview;
  final navigatorKey = GlobalKey<NavigatorState>();

  Widget app({
    ThemeData Function(ThemeData theme)? buildTheme,
    Widget Function(BuildContext context, UiTabs tabs)? buildTabs,
    TransitionBuilder? builder,
  }) => ValueListenableBuilder(
    valueListenable: host.chosenLanguage,
    builder: (context, _, _) => PixavelApp.session(
      session: session,
      language: host.chosenLanguage,
      // For what Flutter itself says, such as in a calendar.
      locale: _locale(host.language),
      supportedLocales: [for (final language in kMaterialSupportedLanguages) Locale(language)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      openClient: openClient,
      navigatorKey: navigatorKey,
      buildTheme: buildTheme,
      buildTabs: buildTabs,
      builder: builder,
    ),
  );

  /// English for a language that Flutter does not speak, whatever the pages are in.
  static Locale _locale(String tag) {
    final language = tag.split(RegExp('[-_]')).first;
    return Locale(kMaterialSupportedLanguages.contains(language) ? language : 'en');
  }

  /// A client for whoever is signed in now, for pages in an app of your own.
  PixavelClient openClient() => PixavelClient(host, cache: cache, path: path, user: session.user, isPreview: isPreview);

  PixavelClient? _client;
  Object? _clientIsFor;

  /// The same one for every [page] and [view], until somebody else signs in.
  PixavelClient _shared() {
    final now = (session.isSignedIn, session.user, host.language);
    if (_client == null || now != _clientIsFor) {
      _clientIsFor = now;
      _client = openClient();
    }
    return _client!;
  }

  Widget _alone(Widget page) => ListenableBuilder(
    listenable: Listenable.merge([session, host.chosenLanguage]),
    builder: (context, _) => Pixavel(client: _shared(), child: page),
  );

  /// One page of the server, anywhere in an app of your own. No other page is loaded.
  ///
  /// ```dart
  /// Navigator.of(context).push(MaterialPageRoute(builder: (_) => kit.page('offers')));
  /// ```
  ///
  /// If your app has signed somebody in already: `kit.session.signIn(token, user: '7')`.
  Widget page(String name, {Map<String, dynamic> params = const {}}) => _alone(PixavelPage(name, params: params));

  /// Only the body of a page, to stand in a screen of your own.
  Widget view(String name, {Map<String, dynamic> params = const {}}) => _alone(PixavelView(name, params: params));

  /// Opens a page from outside the app, as when somebody taps a notification:
  /// `kit.show('order', {'id': 7})`.
  void show(String page, [Map<String, dynamic> params = const {}]) {
    final context = navigatorKey.currentContext;
    if (context != null) unawaited(host.navigate(context, page, params));
  }
}
