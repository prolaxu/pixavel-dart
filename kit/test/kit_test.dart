import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A picker in which somebody always takes [files].
class FakePicker extends FilePickerPlatform {
  FakePicker(this.files);
  final List<PlatformFile> files;
  FileType? type;
  List<String>? extensions;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    return files;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    this.type = type;
    extensions = allowedExtensions;
    return files.firstOrNull;
  }
}

base class FakeFile extends PlatformFile {
  FakeFile(this.name, this.text);
  @override
  final String name;
  final String text;

  Uint8List get _bytes => utf8.encode(text);
  @override
  Uri get uri => Uri.parse('content://files/$name');
  @override
  Never get xFile => throw UnimplementedError();
  @override
  int? lengthSync() => _bytes.length;
  @override
  Future<int?> length() async => _bytes.length;
  @override
  Future<Uint8List> readAsBytes() async => _bytes;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_bytes);
}

void main() {
  late List<http.Request> requests;
  late PixavelSession session;

  KitHost host(http.Response Function(http.Request) answer) => KitHost(
    Uri.parse('https://shop.test/app/'),
    session: session,
    client: MockClient((request) async {
      requests.add(request);
      return answer(request);
    }),
  );
  http.Response json(Object? body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  setUp(() async {
    requests = [];
    SharedPreferences.setMockInitialValues({});
    session = await PixavelSession.open(MemoryVault());
  });

  test('a request carries the token, its query and JSON', () async {
    await session.signIn('secret');
    final answer = await host((_) => json({'data': 'नमस्ते'})).send(
      'POST',
      'api/x',
      query: {
        'on': true,
        'tags': ['a', 'b'],
        'none': null,
      },
      body: {'qty': 2},
    );
    expect(answer.body, {'data': 'नमस्ते'});
    final sent = requests.single;
    expect(sent.url.path, '/app/api/x');
    expect(sent.url.queryParameters, {'on': '1', 'tags[0]': 'a', 'tags[1]': 'b'});
    expect(sent.headers['Authorization'], 'Bearer secret');
    expect(sent.headers['Accept'], 'application/json');
    expect(jsonDecode(sent.body), {'qty': 2});
  });

  test('the token never goes to another server', () async {
    await session.signIn('secret');
    final kit = host((_) => json(null));
    for (final path in ['https://evil.test/x', '//evil.test/x', 'http://shop.test/x']) {
      await expectLater(kit.request('GET', path), throwsArgumentError);
    }
    expect(requests, isEmpty);
  });

  test('no connection and a page instead of JSON are answers too', () async {
    expect((await host((_) => throw http.ClientException('down')).request('GET', 'x')).status, 0);
    final proxy = await host((_) => http.Response('<html>502</html>', 502)).request('GET', 'x');
    expect((proxy.status, proxy.body), (502, null));
  });

  Future<Object?> pick(WidgetTester tester, KitHost kit, Map<String, dynamic> args) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final picked = await tester.runAsync(() => kit.native(context, 'pick_file', args));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('a file is sent, and what the server says about it is kept', (tester) async {
    final picker = FakePicker([FakeFile('a.png', 'one'), FakeFile('b.pdf', 'two')]);
    FilePickerPlatform.instance = picker;
    var id = 0;
    final kit = host(
      (_) => json({
        'data': {'id': ++id},
      }),
    );
    expect(
      await pick(tester, kit, {
        'multiple': true,
        'accept': ['image', 'pdf'],
        'to': 'api/photos',
      }),
      [
        {'name': 'a.png', 'id': 1},
        {'name': 'b.pdf', 'id': 2},
      ],
    );
    expect(picker.extensions, containsAll(['png', 'pdf']));
    expect(requests.first.url.path, '/app/api/photos');
    expect(requests.first.body, allOf(contains('name="file"; filename="a.png"'), contains('one')));

    expect(
      await pick(tester, kit, {
        'accept': ['image'],
      }),
      {'name': 'a.png', 'id': 3},
    );
    expect(picker.type, FileType.image);
    expect(requests.last.url.path, '/app/api/files');
  });

  testWidgets('a file says how far it is, and is sent again when the token ran out', (tester) async {
    await session.signIn('old', refresh: 'r', refreshUrl: 'api/refresh');
    FilePickerPlatform.instance = FakePicker([FakeFile('a.png', 'one'), FakeFile('b.png', 'two')]);
    final kit = host(
      (request) => request.url.path.endsWith('api/refresh')
          ? json({'token': 'new'})
          : request.headers['Authorization'] == 'Bearer new'
          ? json({
              'data': {'id': 1},
            })
          : json(null, 401),
    );
    final shares = <double>[];
    expect(await pick(tester, kit, {'multiple': true, 'progress': shares.add}), hasLength(2));
    expect(shares, [.5, .5, 1]);
    expect(requests.map((r) => r.url.path.split('/').last), ['files', 'refresh', 'files', 'files']);
    expect(requests[2].body, contains('one'));
    expect(session.token, 'new');
  });

  testWidgets('a file that is refused says why, and the ones before it are kept', (tester) async {
    FilePickerPlatform.instance = FakePicker([FakeFile('a', '1'), FakeFile('b', '2'), FakeFile('c', '3')]);
    final kit = host(
      (_) => requests.length < 2
          ? json({
              'data': {'id': 1},
            })
          : json({
              'message': 'Check the form.',
              'errors': {
                'file': ['Too big.'],
              },
            }, 422),
    );
    expect(await pick(tester, kit, {'multiple': true}), hasLength(1));
    expect(requests, hasLength(2));
    expect(find.text('Too big.'), findsOneWidget);
  });

  testWidgets('choosing nothing changes nothing, and an expired session ends', (tester) async {
    FilePickerPlatform.instance = FakePicker([]);
    expect(await pick(tester, host((_) => json(null)), {}), isNull);
    await session.signIn('old');
    FilePickerPlatform.instance = FakePicker([FakeFile('a', '1')]);
    expect(await pick(tester, host((_) => json(null, 401)), {}), isNull);
    expect(session.isExpired, isTrue);
  });

  testWidgets('a link only starts what a link may', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    for (final url in ['file:///etc/passwd', 'intent://x', 'javascript:alert(1)', '', 'null']) {
      expect(await host((_) => json(null)).native(context, 'open', {'url': url}), isFalse);
    }
  });

  test('an app installed again does not find somebody signed in', () async {
    final vault = MemoryVault();
    await vault.write('{"token":"old","user":"1"}');
    expect((await PixavelKit.open('https://shop.test', vault: vault)).session.isSignedIn, isFalse);
    await vault.write('{"token":"new","user":"1"}');
    expect((await PixavelKit.open('https://shop.test', vault: vault)).session.token, 'new');
  });

  testWidgets('the whole app: sign in, a page from outside, and sign out', (tester) async {
    Map page(String text, [List<Map> tap = const []]) => {
      'schema': 1,
      'title': 'T',
      'body': {
        'type': 'button',
        'props': {'label': text},
        'on': {'tap': tap},
      },
    };
    final kit = await PixavelKit.open(
      'https://shop.test',
      vault: MemoryVault(),
      host: (server, own) => KitHost(
        server,
        session: own,
        client: MockClient((request) async {
          final isGuest = !request.headers.containsKey('Authorization');
          return switch (request.url.pathSegments.last) {
            'manifest' => json({
              'schema': 1,
              'app': {'title': 'Shop', 'home': isGuest ? 'login' : 'home'},
              'pages': isGuest ? {'login': '1'} : {'home': '1', 'order': '1'},
            }),
            'login' when request.method == 'POST' => json({'token': 't', 'user': 7}),
            'login' => json(
              page('Sign in', [
                {
                  'do': 'request',
                  'method': 'POST',
                  'url': 'api/login',
                  'then': [
                    {
                      'do': 'sign_in',
                      'token': {r'$': 'event.token'},
                      'user': {r'$': 'event.user'},
                    },
                  ],
                },
              ]),
            ),
            'home' => json(
              page('Sign out', [
                {'do': 'sign_out'},
              ]),
            ),
            _ => json(page('Your order')),
          };
        }),
      ),
    );
    await tester.pumpWidget(kit.app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(kit.session.user, '7');
    kit.show('order', {'id': 7});
    await tester.pumpAndSettle();
    expect(find.text('Your order'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('another language: the pages, the calendar, and still so after a restart', (tester) async {
    final asked = <String?>[];
    KitHost host(Uri server, PixavelSession session) => KitHost(
      server,
      session: session,
      client: MockClient((request) async {
        asked.add(request.headers['Accept-Language']);
        final isNepali = request.url.queryParameters['lang'] == 'ne';
        final body = request.url.path.endsWith('manifest')
            ? {
                'schema': 1,
                'app': {'title': 'Shop', 'home': 'home'},
                'shared': {
                  'state': {'cart': 0},
                },
                'pages': {'home': isNepali ? 'n' : 'e'},
              }
            : {
                'schema': 1,
                'title': isNepali ? 'पसल' : 'Shop',
                'body': {
                  'type': 'column',
                  'children': [
                    for (final (label, action) in [
                      ('Add', {'do': 'set', 'path': 'shared.cart', 'value': 3}),
                      (
                        'Nepali',
                        {
                          'do': 'native',
                          'name': 'language',
                          'args': {'to': 'ne'},
                        },
                      ),
                      ('Phone', {'do': 'native', 'name': 'language'}),
                    ])
                      {
                        'type': 'button',
                        'props': {'label': label},
                        'on': {
                          'tap': [action],
                        },
                      },
                    {
                      'type': 'text',
                      'props': {
                        'text': {
                          r'$t': [
                            'cart ',
                            {r'$': 'shared.cart'},
                          ],
                        },
                      },
                    },
                  ],
                },
              };
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      }),
    );
    Future<void> start() async {
      await tester.pumpWidget((await PixavelKit.open('https://shop.test', host: host, vault: MemoryVault())).app());
      await tester.pumpAndSettle();
    }

    String calendar() => MaterialLocalizations.of(tester.element(find.text('Nepali'))).cancelButtonLabel;

    await start();
    expect(find.text('Shop'), findsOneWidget);
    expect(asked.last, 'en-US');
    expect(calendar(), 'Cancel');
    await tester.tap(find.text('Add'));
    await tester.tap(find.text('Nepali'));
    await tester.pumpAndSettle();
    expect(find.text('पसल'), findsOneWidget);
    expect(find.text('cart 3'), findsOneWidget, reason: 'the same person goes on');
    expect(asked.last, 'ne');
    expect(calendar(), isNot('Cancel'));

    await tester.pumpWidget(const SizedBox());
    await start();
    expect(find.text('पसल'), findsOneWidget);
    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();
    expect(find.text('Shop'), findsOneWidget);
  });
}
