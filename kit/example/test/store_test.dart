import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The whole app against the real server:
///
///   php -S 127.0.0.1:8000 examples/store/index.php        in pixavel-php
///   flutter test                                          here
///
/// SERVER=address is for another one, and SHOTS=folder with --update-goldens takes pictures.
class PickingHost extends KitHost {
  PickingHost(super.server, {super.session});

  /// There is no picker in a test; the rest of the way is the real one.
  @override
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) async {
    if (name != 'pick_file') return super.native(context, name, args);
    final answer = await send(
      'POST',
      uploads,
      body: http.MultipartFile.fromBytes('file', List.filled(1000, 7), filename: 'me.png'),
    );
    return {'name': 'me.png', ...(answer.body! as Map)['data'] as Map};
  }
}

void main() {
  final server = Platform.environment['SERVER'] ?? 'http://127.0.0.1:8000', shots = Platform.environment['SHOTS'];

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 16; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(find.text(text).hitTestable().first);
    await settle(t);
  }

  Future<void> shot(String name) async {
    if (shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$shots/$name.png'));
  }

  Future<void> font(String family, String file) async {
    final bytes = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/$file');
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes.readAsBytesSync())))).load();
  }

  testWidgets('sign in, look around, send a photo, sign out', (t) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    t.view
      ..physicalSize = const Size(800, 1720)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final vault = MemoryVault();
    late PixavelKit kit;
    Future<void> start() async {
      await t.runAsync(() async {
        await font('Roboto', 'Roboto-Regular.ttf');
        await font('MaterialIcons', 'MaterialIcons-Regular.otf');
        kit = await PixavelKit.open(
          server,
          vault: vault,
          host: (server, own) => PickingHost(server, session: own),
        );
      });
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: kit.app()));
      await settle(t);
    }

    await start();
    expect(find.text('Welcome back'), findsOneWidget, reason: 'Is the server running?');
    await tap(t, 'Sign in');
    expect(find.text('This is required.'), findsNWidgets(2));
    await t.enterText(find.byType(TextField).first, 'asha@example.com');
    await t.enterText(find.byType(TextField).last, 'rivers');
    await tap(t, 'Sign in');
    expect(find.text('The email or the password is wrong.'), findsOneWidget);
    await shot('70_login');
    await t.enterText(find.byType(TextField).last, 'mountains');
    await tap(t, 'Sign in');
    expect(find.text('Hello Asha'), findsOneWidget);
    expect(find.text('Check the form.'), findsNothing);
    await shot('71_home');

    await start();
    expect(find.text('Hello Asha'), findsOneWidget, reason: 'after a restart, name and all');

    await tap(t, 'Orders');
    await shot('72_orders');
    await t.enterText(find.byType(TextField).hitTestable(), 'Dolma 12');
    await settle(t);
    await t.tap(find.text('Dolma 12').last);
    await settle(t);
    expect(find.text('Order'), findsOneWidget);
    await t.pageBack();
    await settle(t);

    await tap(t, 'Me');
    await tap(t, 'Add');
    expect(find.text('me.png'), findsOneWidget);
    await tap(t, 'Save');
    expect(find.text('Saved'), findsOneWidget);
    await shot('73_account');
    await tap(t, 'Sign out');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(await vault.read(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
