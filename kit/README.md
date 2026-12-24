# Pixavel kit

A whole app from your server's pages:

```dart
import 'package:pixavel_kit/pixavel_kit.dart';

void main() => runPixavel('https://shop.example.com');
```

```sh
flutter pub add pixavel_kit
```

It is [Pixavel](https://github.com/prolaxu/pixavel-dart) with the parts every app needs:

| What | With |
|---|---|
| Requests, with the token of who is signed in | http |
| The token, in Keychain or Keystore | flutter_secure_storage |
| Pages and `shared` between runs, also offline | shared_preferences |
| `Ui::file()`: choose, upload, keep the answer | file_picker |
| `Action::native('open', ['url' => 'tel:…'])` | url_launcher |

## One page of an app you have

```dart
final kit = await PixavelKit.open('https://shop.example.com');     // once, when the app starts

Navigator.of(context).push(MaterialPageRoute(builder: (_) => kit.page('offers')));
```

Only that page is loaded, and only when it is opened. `kit.view('offers')` is its body alone, for a screen of
your own. If your app has signed somebody in already, call `kit.session.signIn(token, user: '7')`.

## Before a release

- **Android:** add `<uses-permission android:name="android.permission.INTERNET"/>` to
  `android/app/src/main/AndroidManifest.xml`. Flutter adds it only to debug builds.
- **iPhone:** `Ui::file(accept: ['image'])` needs `NSPhotoLibraryUsageDescription` in `Info.plist`.
- **Links:** both systems want a list of the kinds of link the app opens; see url_launcher.
- **Address:** use https. The token goes with every request.
- **Crashes:** Pixavel reports what goes wrong through `FlutterError.reportError`, which Crashlytics
  and Sentry listen to.

## Uploads

A file goes as `file` to `api/files`, or to the address in `Ui::file(..., to: 'api/photos')`. Answer with
`{"data": {"id": 7}}`; state then holds `{name, id}`. A 422 about `file` is shown to the person. Check
the type and size on your server.

## Your own parts

```dart
class MyHost extends KitHost {
  MyHost(super.server, {super.session});

  @override
  List<PixavelPlugin> get plugins => const [ShopPlugin()];

  @override
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) =>
      name == 'scan' ? scan() : super.native(context, name, args);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final kit = await PixavelKit.open('https://shop.example.com',
      host: (server, session) => MyHost(server, session: session));
  runApp(kit.app());
}
```

## Notifications

They need a Firebase project of your own, so they are in [`pixavel_push`](https://github.com/prolaxu/pixavel-dart/tree/main/addons/pixavel_push).
With another service, open a page with `kit.show('order', {'id': 7})` when somebody taps one.

## Example

`example/` is a store with a login; its server is `examples/store` in pixavel-php. On a Linux
computer, flutter_secure_storage needs the package `libsecret-1-dev` to build.
