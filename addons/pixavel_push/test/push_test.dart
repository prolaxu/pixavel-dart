import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:pixavel_push/pixavel_push.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePush implements PushSource {
  FakePush({this.allows = true, this.started});
  bool allows;
  int asked = 0;
  Map<String, dynamic>? started;
  final tokens = StreamController<String>.broadcast(), taps = StreamController<Map<String, dynamic>>.broadcast();
  String now = 'phone-1';

  @override
  Future<bool> ask() async {
    asked++;
    return allows;
  }

  @override
  Future<String?> token() async => now;
  @override
  Stream<String> get newTokens => tokens.stream;
  @override
  Stream<Map<String, dynamic>> get arrived => const Stream.empty();
  @override
  Stream<Map<String, dynamic>> get tapped => taps.stream;
  @override
  Future<Map<String, dynamic>?> first() async => started;
}

void main() {
  late List<String> devices;
  setUp(() {
    devices = [];
    SharedPreferences.setMockInitialValues({});
  });

  Future<PixavelKit> open() => PixavelKit.open(
    'https://shop.test',
    vault: MemoryVault(),
    host: (server, session) => KitHost(
      server,
      session: session,
      client: MockClient((request) async {
        final path = request.url.path, isGuest = !request.headers.containsKey('Authorization');
        if (path.endsWith('devices')) {
          devices.add(request.body);
          return http.Response('{}', 200);
        }
        final body = path.endsWith('manifest')
            ? {
                'schema': 1,
                'app': {'title': 'Shop', 'home': isGuest ? 'login' : 'home'},
                'pages': isGuest ? {'login': '1'} : {'home': '1', 'order': '1'},
              }
            : {
                'schema': 1,
                'title': 'T',
                'body': {
                  'type': 'text',
                  'props': {
                    'text': {
                      r'$t': [
                        '${path.split('/').last} ',
                        {r'$': 'params.id'},
                      ],
                    },
                  },
                },
              };
        return http.Response(jsonEncode(body), 200);
      }),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  const about7 = {'page': 'order', 'params': '{"id":7}'};

  testWidgets('the server learns where to reach whoever signs in, and nobody is asked before', (tester) async {
    final kit = await open(), push = FakePush();
    await PixavelPush(kit, source: push).start();
    await tester.pumpWidget(kit.app());
    await settle(tester);
    expect(push.asked, 0);

    await kit.session.signIn('t', user: '1');
    await settle(tester);
    expect(devices.map((body) => (jsonDecode(body) as Map)['token']), ['phone-1']);

    push
      ..now = 'phone-2'
      ..tokens.add('phone-2');
    await settle(tester);
    expect(devices, hasLength(2));

    push.taps.add(about7);
    await settle(tester);
    expect(find.text('order 7'), findsOneWidget);
    push.taps
      ..add({'page': 'order', 'params': 'not json'})
      ..add(const {});
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a notification that starts the app waits until somebody has signed in', (tester) async {
    final kit = await open();
    unawaited(PixavelPush(kit, source: FakePush(started: about7)).start());
    await tester.pumpWidget(kit.app());
    await settle(tester);
    expect(find.text('login '), findsOneWidget);
    await kit.session.signIn('t', user: '1');
    await settle(tester);
    expect(find.text('order 7'), findsOneWidget);
  });

  testWidgets('and one for somebody signed in opens over the home page', (tester) async {
    final kit = await open();
    await kit.session.signIn('t', user: '1');
    unawaited(PixavelPush(kit, source: FakePush(allows: false, started: about7)).start());
    await tester.pumpWidget(kit.app());
    await settle(tester);
    expect(find.text('order 7'), findsOneWidget);
    expect(devices, isEmpty, reason: 'they do not want any');
    await tester.pageBack();
    await settle(tester);
    expect(find.text('home '), findsOneWidget);
  });
}
