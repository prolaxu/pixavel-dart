import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../core/definition.dart';
import '../core/json.dart';
import '../core/state.dart';
import 'host.dart';
import 'plugin.dart';

/// Where pages are kept between runs. Reading must be instant, so that a known page is
/// there in the first frame; SharedPreferences and Hive both are, once opened.
abstract class PixavelCache {
  String? read(String key);
  void write(String key, String value);
  void remove(String key);
}

/// Forgets everything when the app closes. For tests, and to begin with.
class MemoryCache implements PixavelCache {
  final Map<String, String> _values = {};

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String value) => _values[key] = value;

  @override
  void remove(String key) => _values.remove(key);
}

/// The page could not be had. [status] 0 is no connection, 404 not available.
class PageFailure implements Exception {
  const PageFailure(this.status);
  final int status;

  @override
  String toString() => 'PageFailure($status)';
}

typedef _Held = ({String hash, UiDefinition page});

/// Fetches pages and keeps them, and holds the state they share.
///
/// A page that is held and still current costs no request at all: the manifest lists a
/// hash for each, and only a page whose hash changed is fetched again. A new version is
/// used the next time the page opens. Only when the server says so at that moment, through
/// [PixavelHost.listen], is an open page redrawn, and never one somebody is filling in.
class PixavelClient {
  PixavelClient(this.host, {PixavelCache? cache, this.path = 'api/pixavel', this.user = '', this.isPreview = false})
    : _cache = cache ?? MemoryCache(),
      _language = host.language {
    _manifest = _readJson(_manifestKey);
    speak(host, asMap(_manifest?['words']));
    _addShared();
    shared.onWrite = _keepShared;
  }

  final PixavelHost host;

  /// Everything pages can use by name.
  late final UiRegistry registry = UiRegistry(host);
  final PixavelCache _cache;

  /// Pages differ by it, and [shared] does not. A client keeps the one it began with.
  final String? _language;

  /// Where the server answers, below the host's base address.
  final String path;

  /// Whose pages these are. They differ by permission, and [shared] is theirs alone, so
  /// give every account (and tenant) its own value and make a new client
  /// when it changes.
  final String user;

  /// For whoever is writing the pages: a new version is shown at once, also in the middle
  /// of a form, with what was typed.
  final bool isPreview;

  /// The topic of the pages themselves, as opposed to what they show.
  static const pagesTopic = '_pages';

  final Set<void Function()> _designWatchers = {};
  StreamSubscription<void>? _design;
  String? _designLive;

  /// What pages read and write as `shared.…`. The app may do so too: after signing in,
  /// `client.shared.write('user', {...})`.
  final UiState shared = UiState();

  final Map<String, _Held> _pages = {};
  final Map<String, Future<UiDefinition>> _loading = {};
  Map? _manifest;
  DateTime? _synced;
  Future<bool>? _syncing;
  bool _keeping = false;

  String get _in => _language == null ? '' : '/$_language';
  String get _manifestKey => 'pixavel/$user/manifest$_in';
  String get _sharedKey => 'pixavel/$user/shared';
  String _pageKey(String name) => 'pixavel/$user/page/$name$_in';

  /// The `app` part of the manifest, for a full app.
  Map? get app => switch (_manifest?['app']) {
    final Map app when app['home'] is String => app,
    _ => null,
  };

  /// How to hear about changes, for [PixavelHost.listen].
  Map<String, dynamic> get live => asMap(_manifest?['live']).cast();

  /// Calls [watcher] when the server says that pages have changed, and they are known here.
  void watchDesign(void Function() watcher) {
    _designWatchers.add(watcher);
    _listenForDesign();
  }

  void unwatchDesign(void Function() watcher) {
    _designWatchers.remove(watcher);
    if (_designWatchers.isNotEmpty) return;
    unawaited(_design?.cancel());
    _design = _designLive = null;
  }

  /// Again when the server has moved.
  void _listenForDesign() {
    final now = jsonEncode(live);
    if (_designWatchers.isEmpty || now == _designLive) return;
    unawaited(_design?.cancel());
    _designLive = now;
    _design = host.listen(pagesTopic, live).listen((_) => _redesign(), onError: reportError);
  }

  Future<void> _redesign() async {
    // An answer already on its way may be from just before.
    await _syncing;
    if (!await sync()) return;
    for (final watcher in _designWatchers.toList()) {
      watcher();
    }
  }

  Map get _hashes => asMap(_manifest?['pages']);

  /// Asks what changed. Call it when the app starts or comes back to the front; pages
  /// also call it, at most every five minutes. False when the server could not be asked.
  Future<bool> sync({Duration olderThan = Duration.zero}) {
    if (_synced case final at? when DateTime.now().difference(at) < olderThan) return Future.value(true);
    return _syncing ??= _sync().whenComplete(() => _syncing = null);
  }

  Future<bool> _sync() async {
    final response = await _get('manifest');
    final manifest = response.body;
    if (!response.ok || manifest is! Map) return false;

    final before = _hashes.keys.toList();
    _manifest = manifest;
    _synced = DateTime.now();
    _write(_manifestKey, manifest);
    speak(host, asMap(manifest['words']));
    for (final gone in before.where((name) => !_hashes.containsKey(name))) {
      _pages.remove(gone);
      _cache.remove(_pageKey(gone));
    }
    _addShared();
    _listenForDesign();
    // What was written before anybody knew that it is to be kept.
    if (_kept.isNotEmpty) _keepShared('${_kept.first}');
    return true;
  }

  /// Takes everything of this user off the phone: pages, and what was kept of [shared].
  void forget() {
    for (final name in _hashes.keys) {
      _cache.remove(_pageKey('$name'));
    }
    _cache
      ..remove(_manifestKey)
      ..remove(_sharedKey);
    _pages.clear();
    _manifest = null;
    // Nothing may be written again after this.
    shared.onWrite = null;
  }

  /// The page, if it is held and nothing says it is old. No waiting, so no spinner.
  UiDefinition? ready(String name) {
    final held = _held(name);
    return held != null && (_manifest == null || held.hash == _hashes[name]) ? held.page : null;
  }

  /// The page, fetched if need be. Throws [PageFailure] or [UiTooNew].
  Future<UiDefinition> load(String name) async {
    if (ready(name) case final page?) return page;
    // The braces matter: returning what remove() gives would make it wait for itself.
    return _loading[name] ??= _load(name).whenComplete(() {
      _loading.remove(name);
    });
  }

  Future<UiDefinition> _load(String name) async {
    if (_manifest == null) {
      await sync();
      if (ready(name) case final page?) return page;
    }

    final hash = _hashes[name];
    final response = await _get('pages/$name');
    if (response.ok && response.body is Map) {
      final page = UiDefinition.parse(response.body as Map);
      // A page newer than the manifest has no hash. It is fetched again next time.
      if (hash is String) {
        _pages[name] = (hash: hash, page: page);
        _write(_pageKey(name), {'hash': hash, 'page': response.body});
      }
      return page;
    }

    // Offline, or the server is down: yesterday's page is better than none.
    if (response.status == 0 || response.status >= 500) {
      if (_held(name) case final held?) return held.page;
    }
    throw PageFailure(response.ok ? 500 : response.status);
  }

  _Held? _held(String name) {
    if (_pages[name] case final held?) return held;
    if (_readJson(_pageKey(name)) case {'hash': final String hash, 'page': final Map json}) {
      try {
        return _pages[name] = (hash: hash, page: UiDefinition.parse(json));
      } catch (_) {
        // Kept by another version of this package. It is fetched again.
      }
    }
    return null;
  }

  Future<UiResponse> _get(String what) =>
      // The server can then tell an app that is too old for a page.
      host.send('GET', '$path/$what', query: {'schema': UiDefinition.schema, 'lang': ?_language});

  /// Gives each shared name its first value: the one kept from last time, or the
  /// server's. A name that already has one is left alone.
  void _addShared() {
    if (_manifest?['shared'] case {'state': final Map state}) {
      final kept = _readJson(_sharedKey) ?? const {};
      for (final MapEntry(:key, :value) in state.entries) {
        final name = '$key';
        if (shared.read(name) == null) shared.write(name, _kept.contains(name) ? kept[name] ?? value : value);
      }
    }
  }

  /// What the server's `shared()` names.
  Iterable<String> get sharedNames => asMap(asMap(_manifest?['shared'])['state']).keys.map((name) => '$name');

  List get _kept => asList(asMap(_manifest?['shared'])['keep']);

  /// Once for all writes of one moment, however many there are.
  void _keepShared(String path) {
    if (_keeping || !_kept.contains(path.split('.').first)) return;
    _keeping = true;
    scheduleMicrotask(() {
      _keeping = false;
      _write(_sharedKey, {for (final name in _kept) '$name': shared.read('$name')});
    });
  }

  Map? _readJson(String key) {
    try {
      final text = _cache.read(key);
      final json = text == null ? null : jsonDecode(text);
      return json is Map ? json : null;
    } catch (_) {
      return null;
    }
  }

  /// A full disk must not stop a page that is already here.
  void _write(String key, Object json) {
    try {
      _cache.write(key, jsonEncode(json));
    } catch (error, stack) {
      reportError(error, stack);
    }
  }
}

/// Gives the pages below it their client. Put it above the app's navigator.
class Pixavel extends InheritedWidget {
  const Pixavel({required this.client, required super.child, super.key});

  final PixavelClient client;

  static PixavelClient of(BuildContext context) {
    final found = context.dependOnInheritedWidgetOfExactType<Pixavel>();
    if (found == null) {
      throw FlutterError('No Pixavel above this page. Wrap the app in Pixavel(client: ..., child: ...).');
    }
    return found.client;
  }

  @override
  bool updateShouldNotify(Pixavel old) => client != old.client;
}
