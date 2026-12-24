import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// A server that gives guests a login page, and people their own.
class SessionHost extends TestHost {
  SessionHost(this.session)
    : super({
        'login': page(
          column([
            node('field', props: {'label': 'Email'}, model: 'state.email'),
            button('Sign in', [
              {
                'do': 'request',
                'method': 'POST',
                'url': 'api/login',
                'body': {'email': path('state.email')},
                'then': [
                  {
                    'do': 'sign_in',
                    'token': path('event.token'),
                    'user': path('event.user'),
                    'shared': {'me': path('event.user')},
                  },
                  {'do': 'toast', 'message': 'never'},
                ],
              },
            ]),
          ]),
          state: {'email': ''},
        ),
        'home': page(
          column([
            text({
              r'$t': ['Hello ', path('shared.me')],
            }),
            text({
              r'$t': ['cart ', path('shared.cart')],
            }),
            button('Add', [
              {'do': 'set', 'path': 'shared.cart', 'value': 5},
            ]),
            button('Next', [
              {'do': 'navigate', 'to': 'next'},
            ]),
            button('Leave', [
              {'do': 'sign_out'},
            ]),
          ]),
        ),
        'next': page(
          button('Load', [
            {'do': 'request', 'method': 'GET', 'url': 'api/x', 'then': <Object?>[]},
          ]),
        ),
      });

  @override
  final PixavelSession session;
  final List<String?> tokens = [];
  bool isRevoked = false;

  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    tokens.add(session.token);
    calls.add('$method $path');
    if (path == 'api/login') {
      final name = '${(body! as Map)['email']}';
      return UiResponse(200, {'token': name.isEmpty ? '' : 't-$name', 'user': name});
    }
    final isGuest = session.token == null;
    if (!isGuest && isRevoked) return const UiResponse(401);
    if (path.endsWith('manifest')) {
      return UiResponse(200, {
        'schema': 1,
        'app': {'title': 'Shop', 'home': isGuest ? 'login' : 'home'},
        'pages': isGuest ? {'login': '1'} : {'home': '1', 'next': '1'},
        'shared': {
          'state': {'me': null, 'cart': 0},
          'keep': ['cart'],
        },
      });
    }
    return UiResponse(200, pages[path.split('/').last] ?? const {});
  }
}

void main() {
  late MemoryVault vault;
  late MemoryCache cache;
  late SessionHost host;

  Future<void> start(WidgetTester tester) async {
    host = SessionHost(await PixavelSession.open(vault));
    await tester.pumpWidget(
      PixavelApp.session(
        key: UniqueKey(),
        session: host.session,
        openClient: () => PixavelClient(host, cache: cache, user: host.session.user),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tap(tester, 'Sign in');
  }

  setUp(() {
    vault = MemoryVault();
    cache = MemoryCache();
  });

  testWidgets('a guest signs in on a page, and is still signed in after a restart', (tester) async {
    await start(tester);
    expect(find.text('Email'), findsOneWidget);
    await signIn(tester, 'asha');
    expect(find.text('Hello asha'), findsOneWidget);
    expect(host.toasts, isEmpty, reason: 'the page is gone, and its steps with it');
    expect(host.tokens.last, 't-asha');

    await start(tester);
    expect(find.text('Sign in'), findsNothing);
    expect(find.text('cart 0'), findsOneWidget);
  });

  testWidgets('signing out leaves nothing for the next person', (tester) async {
    await start(tester);
    await signIn(tester, 'asha');
    await tap(tester, 'Add');
    expect(find.text('cart 5'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tap(tester, 'Next');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'Leave');
    expect(find.text('Email'), findsOneWidget);
    expect(await vault.read(), isNull);
    await signIn(tester, 'asha');
    expect(find.text('cart 0'), findsOneWidget, reason: 'also kept state went');
  });

  testWidgets('a 401 closes every page, says why, and the cart is there again after signing in', (tester) async {
    await start(tester);
    await signIn(tester, 'asha');
    await tap(tester, 'Add');
    await tester.pump(const Duration(seconds: 2));
    await tap(tester, 'Next');
    host.isRevoked = true;
    await tap(tester, 'Load');
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Load'), findsNothing);
    expect(find.text(host.word(UiWord.signedOut)), findsOneWidget);
    host.isRevoked = false;
    await signIn(tester, 'asha');
    expect(find.text('cart 5'), findsOneWidget);
  });

  testWidgets('somebody else does not get what the one before kept', (tester) async {
    await start(tester);
    await signIn(tester, 'asha');
    await tap(tester, 'Add');
    await tester.pump(const Duration(seconds: 2));
    host.isRevoked = true;
    await tap(tester, 'Next');
    expect(find.text('Email'), findsOneWidget, reason: 'a page that is refused ends it too');
    host.isRevoked = false;
    await signIn(tester, 'bina');
    expect(find.text('Hello bina'), findsOneWidget);
    expect(find.text('cart 0'), findsOneWidget);
  });

  testWidgets('no token, and nobody is signed in', (tester) async {
    await start(tester);
    await tap(tester, 'Sign in');
    expect(host.session.isSignedIn, isFalse);
    expect(tester.takeException(), isStateError);
  });

  test('a safe that is broken or cannot be read means signing in again', () async {
    for (final text in ['not json', '[]', '{"token":5}', '{}']) {
      vault = MemoryVault();
      await vault.write(text);
      expect((await PixavelSession.open(vault)).isSignedIn, isFalse);
    }
    expect((await PixavelSession.open(_BrokenVault())).isSignedIn, isFalse);
  });

  test('a late 401 to an old token does not end a new session', () async {
    final session = await PixavelSession.open(MemoryVault());
    await session.signIn('old');
    await session.signIn('new');
    expect(session.token, 'new');
    await session.signOut();
    expect(session.isExpired, isFalse);
  });

  group('a token that ran out', () {
    late PixavelSession session;
    late _RenewingHost host;

    setUp(() async {
      vault = MemoryVault();
      session = await PixavelSession.open(vault);
      await session.signIn('t0', user: '7', refresh: 'r0', refreshUrl: 'api/refresh');
      host = _RenewingHost(session);
    });

    test('is renewed once for all that ask, and nobody notices', () async {
      var changes = 0;
      session.addListener(() => changes++);
      final answers = await Future.wait([for (var i = 0; i < 5; i++) host.send('GET', 'api/$i')]);
      expect(answers.map((a) => a.status), everyElement(200));
      expect(host.renewals, ['r0']);
      expect(changes, 0, reason: 'the pages stay as they are');

      // The next one uses the refresh token that came with it, also after a restart.
      final reopened = await PixavelSession.open(vault);
      expect(reopened.token, 't1');
      final later = _RenewingHost(reopened)..valid = 't2';
      expect((await later.send('GET', 'api/x')).status, 200);
      expect(later.renewals, ['r1']);
    });

    test('a file is made anew for the second time', () async {
      var made = 0;
      await host.send('POST', 'api/files', body: () => 'file ${++made}');
      expect(host.bodies, ['file 1', 'file 2']);
    });

    test('without a connection, or with a server in trouble, nobody is signed out', () async {
      for (final status in [0, 408, 429, 500, 503]) {
        host.refusal = status;
        expect((await host.send('GET', 'api/x')).status, status);
        expect(session.isSignedIn, isTrue);
      }
      host.refusal = null;
      expect((await host.send('GET', 'api/x')).status, 200);
    });

    test('a refresh token that is refused ends the session, and keeps nothing', () async {
      host.refusal = 401;
      expect((await host.send('GET', 'api/x')).status, 401);
      expect(session.isExpired, isTrue);
      expect(await vault.read(), isNull);
      await host.send('GET', 'api/x');
      expect(host.renewals, hasLength(1));
    });

    test('a new token that is refused too ends the session instead of asking forever', () async {
      host.valid = 'none';
      expect((await host.send('GET', 'api/x')).status, 401);
      expect(session.isExpired, isTrue);
      expect(host.renewals, hasLength(1));
    });

    test('signing out while it is renewed stays signed out', () async {
      final asked = host.send('GET', 'api/x');
      await host.isRenewing.future;
      await session.signOut();
      expect((await asked).status, 401);
      expect(session.token, isNull);
      expect(await vault.read(), isNull);
    });

    test('and somebody else who signs in then keeps their own token', () async {
      final asked = host.send('GET', 'api/x');
      await host.isRenewing.future;
      await session.signOut();
      await session.signIn('b0', user: '8');
      expect((await asked).status, 401);
      expect(session.token, 'b0');
      expect(session.isSignedIn, isTrue);
    });
  });
}

/// Takes only [valid], and gives t1, t2… for r0, r1….
class _RenewingHost extends TestHost {
  _RenewingHost(this.session) : super({});
  @override
  final PixavelSession session;
  String valid = 't1';
  int? refusal;
  final isRenewing = Completer<void>();
  final renewals = <Object?>[], bodies = <Object?>[];

  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    final token = session.token;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    if (path != 'api/refresh') {
      bodies.add(body);
      return UiResponse(token == valid ? 200 : 401);
    }
    final given = '${(body! as Map)['refresh_token']}', next = int.parse(given.substring(1)) + 1;
    renewals.add(given);
    if (!isRenewing.isCompleted) isRenewing.complete();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (refusal case final status?) return UiResponse(status);
    return UiResponse(200, {
      'data': {'token': 't$next', 'refresh_token': 'r$next'},
    });
  }
}

class _BrokenVault extends MemoryVault {
  @override
  Future<String?> read() => throw StateError('locked');
}
