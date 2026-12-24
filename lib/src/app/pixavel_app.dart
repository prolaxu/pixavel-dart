import 'package:flutter/material.dart';

import '../core/expr.dart';
import '../core/json.dart';
import 'client.dart';
import 'host.dart';
import 'pixavel_page.dart';
import 'session.dart';

/// The app's main pages, for an app that lays them out its own way: a rail, a drawer.
class UiTabs {
  const UiTabs({required this.tabs, required this.selected, required this.select, required this.body});

  final List<({String page, String label, IconData icon})> tabs;
  final int selected;
  final ValueChanged<int> select;

  /// The open tab. The others are kept as they were left.
  final Widget body;

  /// The usual way: a bar at the bottom.
  Widget bar() => Scaffold(
    body: body,
    bottomNavigationBar: NavigationBar(
      selectedIndex: selected,
      onDestinationSelected: select,
      destinations: [for (final tab in tabs) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
    ),
  );
}

/// A whole app from the server: its title, colours, tabs and pages.
///
/// With [PixavelApp.session] the server's pages also sign people in. An app that signs
/// them in its own way shows this once there is a user, with a client for that user.
class PixavelApp extends StatefulWidget {
  const PixavelApp({
    required PixavelClient this.client,
    this.buildTheme,
    this.buildTabs,
    this.builder,
    this.navigatorKey,
    this.navigatorObservers = const [],
    this.locale,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localizationsDelegates,
    super.key,
  }) : session = null,
       language = null,
       openClient = null;

  /// Opens with a guest's pages or the person's own, and starts over when that changes.
  /// [openClient] makes a client for whoever is in the [session] now:
  ///
  /// ```dart
  /// PixavelApp.session(
  ///   session: session,
  ///   openClient: () => PixavelClient(host, cache: cache, user: session.user),
  /// )
  /// ```
  const PixavelApp.session({
    required PixavelSession this.session,
    required PixavelClient Function() this.openClient,
    this.language,
    this.buildTheme,
    this.buildTabs,
    this.builder,
    this.navigatorKey,
    this.navigatorObservers = const [],
    this.locale,
    this.supportedLocales = const [Locale('en', 'US')],
    this.localizationsDelegates,
    super.key,
  }) : client = null;

  /// Null with a [session], which decides.
  final PixavelClient? client;
  final PixavelSession? session;
  final PixavelClient Function()? openClient;

  /// Tells when the person has chosen another language, for which there is another client.
  final Listenable? language;

  /// Adds to the theme made from the server's colour: fonts, button shapes. Called for
  /// light and for dark.
  final ThemeData Function(ThemeData theme)? buildTheme;

  /// Lays out the tabs in place of a bar at the bottom.
  final Widget Function(BuildContext context, UiTabs tabs)? buildTabs;

  // Passed on to MaterialApp.
  final TransitionBuilder? builder;
  final GlobalKey<NavigatorState>? navigatorKey;
  final List<NavigatorObserver> navigatorObservers;
  final Locale? locale;
  final List<Locale> supportedLocales;
  final Iterable<LocalizationsDelegate<dynamic>>? localizationsDelegates;

  @override
  State<PixavelApp> createState() => _PixavelAppState();
}

class _PixavelAppState extends State<PixavelApp> with WidgetsBindingObserver {
  bool _failed = false;
  late PixavelClient _client = widget.client ?? widget.openClient!();
  final _ownNavigator = GlobalKey<NavigatorState>();
  final _messages = GlobalKey<ScaffoldMessengerState>();

  GlobalKey<NavigatorState> get _navigator => widget.navigatorKey ?? _ownNavigator;

  @override
  void initState() {
    super.initState();
    widget.session?.addListener(_somebodyElse);
    widget.language?.addListener(_otherLanguage);
    WidgetsBinding.instance.addObserver(this);
    _client.watchDesign(_redesigned);
    _sync();
  }

  @override
  void didUpdateWidget(PixavelApp old) {
    super.didUpdateWidget(old);
    if (old.language != widget.language) {
      old.language?.removeListener(_otherLanguage);
      widget.language?.addListener(_otherLanguage);
    }
    if (old.session != widget.session) {
      old.session?.removeListener(_somebodyElse);
      widget.session?.addListener(_somebodyElse);
      if (widget.session != null) return _somebodyElse();
    }
    if (widget.client case final client? when client != _client) {
      _client.unwatchDesign(_redesigned);
      _client = client..watchDesign(_redesigned);
      _sync();
    }
  }

  /// Somebody signed in or out. Nothing of the one before may stay open or be kept.
  void _somebodyElse() {
    final session = widget.session!, before = _client;
    // A session that ran out is taken up again, with the draft where it was.
    if (!session.isSignedIn && !session.isExpired) before.forget();
    before.unwatchDesign(_redesigned);
    final client = _client = widget.openClient!()..watchDesign(_redesigned);
    session.takeGiven().forEach(client.shared.write);
    _navigator.currentState?.popUntil((route) => route.isFirst);
    setState(() => _failed = false);
    // What was said to the one before.
    _messages.currentState?.clearSnackBars();
    if (session.isExpired) {
      _messages.currentState?.showSnackBar(SnackBar(content: Text(client.host.word(UiWord.signedOut))));
    }
    _sync();
  }

  /// The same person, with the cart as it was.
  void _otherLanguage() {
    final before = _client..unwatchDesign(_redesigned);
    final client = _client = widget.openClient!()..watchDesign(_redesigned);
    for (final name in before.sharedNames) {
      client.shared.write(name, before.shared.read(name));
    }
    _navigator.currentState?.popUntil((route) => route.isFirst);
    setState(() => _failed = false);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _client.sync(olderThan: const Duration(minutes: 5));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session?.removeListener(_somebodyElse);
    widget.language?.removeListener(_otherLanguage);
    _client.unwatchDesign(_redesigned);
    super.dispose();
  }

  /// Tabs, colours and the title.
  void _redesigned() => setState(() => _failed = _client.app == null);

  Future<void> _sync() async {
    final client = _client, ok = await client.sync();
    // An answer without an app in it cannot start one either.
    if (mounted && client == _client) setState(() => _failed = !ok || client.app == null);
  }

  @override
  Widget build(BuildContext context) {
    final app = _client.app, theme = asMap(app?['theme']), color = _color(theme['color']) ?? Colors.indigo;

    return Pixavel(
      client: _client,
      child: MaterialApp(
        title: asText(app?['title']),
        builder: widget.builder,
        navigatorKey: _navigator,
        scaffoldMessengerKey: _messages,
        navigatorObservers: widget.navigatorObservers,
        locale: widget.locale,
        supportedLocales: widget.supportedLocales,
        localizationsDelegates: widget.localizationsDelegates,
        theme: _theme(color, Brightness.light),
        darkTheme: _theme(color, Brightness.dark),
        themeMode: switch (theme['mode']) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        // One user's pages must not stay open under the next one's.
        home: KeyedSubtree(
          key: ObjectKey(_client),
          child: app == null ? Scaffold(body: Builder(builder: _starting)) : _Home(app, widget.buildTabs),
        ),
      ),
    );
  }

  ThemeData _theme(Color color, Brightness brightness) {
    // Fidelity keeps the brand's own colour; by default Flutter makes a duller one of it.
    final scheme = ColorScheme.fromSeed(
      seedColor: color,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    // On white a dark brand colour can be used as it is; a pale one could not be read.
    final isReadable = brightness == Brightness.light && ThemeData.estimateBrightnessForColor(color) == Brightness.dark;
    final theme = ThemeData(
      colorScheme: isReadable ? scheme.copyWith(primary: color, onPrimary: Colors.white) : scheme,
    );
    return widget.buildTheme?.call(theme) ?? theme;
  }

  Widget _starting(BuildContext context) {
    final host = _client.host;
    if (!_failed) return host.buildLoading(context);
    return host.buildMessage(
      context,
      host.word(UiWord.failed),
      onRetry: () {
        setState(() => _failed = false);
        _sync();
      },
    );
  }

  /// `#0F766E`, or null for anything else.
  static Color? _color(Object? hex) {
    final value = hex is String && hex.length == 7 ? int.tryParse(hex.substring(1), radix: 16) : null;
    return value == null ? null : Color(0xFF000000 | value);
  }
}

class _Home extends StatefulWidget {
  const _Home(this.app, this.buildTabs);
  final Map app;
  final Widget Function(BuildContext context, UiTabs tabs)? buildTabs;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late String _open = asText(widget.app['home']);

  /// A tab never opened costs nothing.
  late final Set<String> _visited = {_open};

  @override
  Widget build(BuildContext context) {
    final icons = Pixavel.of(context).registry.icons;
    final tabs = [
      for (final tab in asMaps(widget.app['tabs']))
        if (tab['page'] case final String page)
          (page: page, label: asText(tab['label']), icon: icons[tab['icon']] ?? Icons.circle_outlined),
    ];
    // A navigation bar needs two.
    if (tabs.length < 2) return PixavelPage(asText(widget.app['home']));

    // The server may have taken the open tab away.
    final open = tabs.indexWhere((tab) => tab.page == _open), shown = open < 0 ? 0 : open;
    _visited.add(tabs[shown].page);

    final all = UiTabs(
      tabs: tabs,
      selected: shown,
      select: (i) => setState(() => _open = tabs[i].page),
      body: IndexedStack(
        index: shown,
        children: [
          for (final (i, tab) in tabs.indexed)
            _visited.contains(tab.page)
                ? TickerMode(
                    key: ValueKey(i),
                    enabled: i == shown,
                    child: PixavelPage(tab.page, key: ValueKey(tab.page)),
                  )
                : SizedBox.shrink(key: ValueKey(i)),
        ],
      ),
    );
    return widget.buildTabs?.call(context, all) ?? all.bar();
  }
}
