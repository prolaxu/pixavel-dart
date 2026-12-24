# pixavel_push

Push notifications for apps made with [pixavel_kit](https://pub.dev/packages/pixavel_kit). A tap opens a page.

You need a Firebase project of your own. Run `flutterfire configure` in your app first, and for an iPhone upload
your APNs key to Firebase.

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final kit = await PixavelKit.open('https://shop.example.com');
  unawaited(PixavelPush(kit).start());
  runApp(kit.app());
}
```

## What your server does

Once somebody has signed in and allowed it, the app sends `POST api/devices` with `token` and `platform`. Keep the
token with the user, and delete it when they sign out or Firebase says that it is gone.

Send with any Firebase library. `data` says what a tap opens, and holds only text:

```json
{
  "notification": {"title": "Your order is on its way"},
  "data": {"page": "order", "params": "{\"id\": 7}"}
}
```

While the app is open, a phone shows nothing by itself. `onArrived` gets the `data` then.
