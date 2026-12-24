# Pixavel for Flutter

Draws Flutter pages from JSON your server writes. One page of an app you already have, or the
whole app. Pages are written with [pixavel-php](https://github.com/prolaxu/pixavel-php).

**[Documentation](https://prolaxu.github.io/pixavel-php/)**, with a picture of every piece.

It has no dependencies: requests and storage are your app's own. For a new app, start with
[`kit/`](kit/README.md) instead: it brings those too, and the app is one line of Dart.

```sh
flutter pub add pixavel
```

## 1. Tell it how to send a request

```dart
class MyHost extends PixavelHost {
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    try {
      final r = await dio.request(path, queryParameters: query, data: body,
          options: Options(method: method, validateStatus: (_) => true));
      return UiResponse(r.statusCode ?? 0, r.data);
    } on DioException {
      return const UiResponse(0);   // no connection
    }
  }
}
```

Your own client adds the token and handles a 401, as it does for the rest of the app.

## 2a. One page of your app

```dart
final client = PixavelClient(MyHost(), cache: MyCache(), user: '${user.id}');

Pixavel(client: client, child: MaterialApp(...));   // above the navigator

const PixavelPage('offers')                 // a whole page
const PixavelView('offers')                 // only its body, in a screen of your own
```

## 2b. A whole app

```dart
runApp(PixavelApp(client: client));
```

An app that signs people in by itself shows its own page until there is a user, and then this.

### Signing in with a page

The server's pages can do it too, with `App::login()` and `Action::signIn()` in PHP:

```dart
final session = await PixavelSession.open(MyVault());        // MyVault: the phone's own safe
final host = MyHost(session);                                // `session` getter, and its token in request()

runApp(PixavelApp.session(
  session: session,
  openClient: () => PixavelClient(host, cache: cache, user: session.user),
));
```

A guest gets the login page. Signing in opens the app again as that person; signing out takes
everything kept for them off the phone. A 401 gets a new token first, if the login gave a refresh
token. Otherwise it also ends the session, but keeps their `shared`
state for when they come back. `PixavelVault` has three methods; write them with
flutter_secure_storage, or use the kit.

## Always set `user`

Pages differ by permission and `shared` state is private, so everything is stored under `user`.
Give each account its own value (add the tenant and language if you have them), and make a new
client when it changes.

## Storage

Without a cache, pages are fetched again after each restart. With one, a known page opens in the
first frame, also offline.

```dart
class MyCache implements PixavelCache {
  MyCache(this.prefs);
  final SharedPreferences prefs;

  @override
  String? read(String key) => prefs.getString(key);
  @override
  void write(String key, String value) => prefs.setString(key, value);
  @override
  void remove(String key) => prefs.remove(key);
}
```

## Add your own

Everything a page uses by name can be added or replaced. Do it in your host, or in a
`PixavelPlugin` to share between apps:

```dart
class CourierPlugin extends PixavelPlugin {
  const CourierPlugin();

  @override
  Map<String, UiBuilder> get components => {
    'price': (b) => PriceTag(amount: b.number('amount') ?? 0, onTap: b.on('tap')),
  };
  @override
  Map<String, UiActionHandler> get actions => {
    'vibrate': (call) => Haptics.vibrate(call.text('ms')),   // what it returns goes to `into`
  };
  @override
  Map<String, UiOperation> get operations => {'double': (args) => asNumber(args[0])! * 2};
  @override
  Map<String, UiRule> get rules => {'phone': (value, _) => isPhone(value) ? null : 'Not a phone number'};
  @override
  Map<String, UiFormat> get formats => {'money': (value) => 'Rs. ${asText(value)}'};
}

class MyHost extends PixavelHost {
  @override
  List<PixavelPlugin> get plugins => const [CourierPlugin()];
}
```

- A name that exists already replaces the original. `b.builtIn()` and `call.builtIn()` still
  give you the original, to add to it.
- A control of your own: wrap it in `UiControl`, and it has a label, rules and server errors.
- A row in a piece of your own: `FittedRow` with `Grow`, in place of `Row` and `Expanded`, never
  runs over the edge of a small screen.
- `b.size('width')` in place of `b.number('width')` for anything measured in pixels.
- `host.send(...)` asks your server as the package does, with a 401 handled. Give a file as a function
  that makes the body, because it may have to be sent twice.
- In an action, throw `UiStop` to end the steps quietly. Anything else thrown is a failure.

## Photos, scanning, maps, videos and push

Each is a package of its own in [`addons/`](addons), named in `plugins`.

## Live updates and languages

The kit has both. In an app with a host of your own, `listen` gives a stream that says when a topic has
changed, and `language` says which language to ask for.

## Change how the app looks and works

| In your host | For |
|---|---|
| `buildPage`, `buildLoading`, `buildMessage` | The frame around a page, waiting, and errors |
| `theme` | Colours, text styles, spacing, and `series` for the colours of charts |
| `native` | `Action::native('scan')`, for something only this app has. `Ui::file()` calls `pick_file`: pick, upload, and return `{name, ...}`, or a list of them. Call `args['progress'](0.4)` on the way to show 40% |
| `navigate`, `back`, `toast` | Your own router and messages |
| `format`, `word`, `imageUrl` | Dates, the package's own words, full image addresses |
| `pageQuery`, `sortQuery`, `readRows`, `encodeList` | An API with its own way of paging and sorting |

`PixavelApp` takes `buildTheme`, and `buildTabs` for a rail or drawer in place of the bottom bar.

## How it stays fast

- A page is compiled once, not read again on each build.
- Each piece listens only to the state it reads, so typing redraws one field, and one row of
  a thousand.
- Lists and tables build only the rows on screen. A table that scrolls sideways is only painted
  again.
- A page is fetched again only when its hash changes. A new version is used the next time the
  page opens, never while somebody is using it.

## Development

```sh
dart format lib test example && dart analyze && flutter test
```

The kit has its own tests: run the same in `kit/`.

`example/` is a tea shop; its server is `examples/shop` in pixavel-php.
