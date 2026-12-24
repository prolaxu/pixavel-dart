import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:pixavel_kit/pixavel_kit.dart';

/// The store on a phone, with its own safe, storage, keyboard and network. Start the server
/// as in test/store_test.dart, and then
///
///   flutter test integration_test --dart-define=SERVER=http://10.0.2.2:8000     Android
///   flutter test integration_test --dart-define=SERVER=http://127.0.0.1:8000    iPhone
class PhoneHost extends KitHost {
  PhoneHost(super.server, {super.session});

  /// Nobody is there to choose a photo; the rest of the way is the real one.
  @override
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) async {
    if (name != 'pick_file') return super.native(context, name, args);
    final answer = await send(
      'POST',
      uploads,
      body: () => http.MultipartFile.fromBytes('file', List.filled(200000, 7), filename: 'me.png'),
    );
    return {'name': 'me.png', ...(answer.body! as Map)['data'] as Map};
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const server = String.fromEnvironment('SERVER', defaultValue: 'http://127.0.0.1:8000');

  Future<void> see(WidgetTester t, String text) async {
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (find.text(text).hitTestable().evaluate().isNotEmpty) {
        await t.pump(const Duration(milliseconds: 500));
        return;
      }
    }
    final seen = t.widgetList<Text>(find.byType(Text)).map((text) => text.data).toList();
    fail('"$text" did not appear. On the screen: $seen');
  }

  Future<void> tap(WidgetTester t, String text) async {
    await see(t, text);
    await t.tap(find.text(text).hitTestable().first);
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('sign in, close the app, look around, send a photo, sign out', (t) async {
    // A session that a run before this one left behind.
    await const SafeVault().clear();
    late PixavelKit kit;
    Future<void> start() async {
      kit = await PixavelKit.open(server, host: (server, session) => PhoneHost(server, session: session));
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: kit.app()));
    }

    await start();
    await see(t, 'Welcome back');
    await t.enterText(find.byType(TextField).first, 'asha@example.com');
    await t.enterText(find.byType(TextField).last, 'mountains');
    await tap(t, 'Sign in');
    await see(t, 'Hello Asha');
    final first = kit.session.token;
    expect(await const SafeVault().read(), contains(first));

    await start();
    await see(t, 'Hello Asha');

    // Its token lives for two seconds, so this one is renewed on the way.
    await Future<void>.delayed(const Duration(seconds: 4));
    await tap(t, 'Orders');
    // The newest order: in a row on a wide phone, and on a card of its own on a narrow one.
    await see(t, 'Bina 120');
    expect(kit.session.token, isNot(first));

    await tap(t, 'Me');
    await tap(t, 'Add');
    await see(t, 'me.png');
    await tap(t, 'Save');
    await see(t, 'Saved');
    await tap(t, 'Sign out');
    await see(t, 'Welcome back');
    expect(await const SafeVault().read(), isNull);
  });
}
