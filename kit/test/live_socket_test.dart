import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel_kit/src/live_socket.dart';

/// Enough of Reverb to be spoken to over a real socket.
class Server {
  late HttpServer _http;
  final sockets = <WebSocket>[];
  final heard = <Map>[];

  Future<int> start([int port = 0]) async {
    _http = await HttpServer.bind('127.0.0.1', port);
    _http.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      say(
        'pusher:connection_established',
        data: jsonEncode({'socket_id': '1.${sockets.length}', 'activity_timeout': 30}),
      );
      socket.listen((message) => heard.add(jsonDecode(message as String) as Map));
    });
    return _http.port;
  }

  void say(String event, {String? channel, Object? data}) =>
      sockets.last.add(jsonEncode({'event': event, 'channel': ?channel, 'data': ?data}));

  List<Object?> names(String event) => [
    for (final m in heard)
      if (m['event'] == event) (m['data'] as Map)['channel'],
  ];

  Future<void> stop() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await _http.close(force: true);
  }
}

Future<void> until(bool Function() done) async {
  for (var i = 0; !done(); i++) {
    if (i > 400) fail('It did not happen.');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Server server;
  late int port;
  setUp(() async => port = await (server = Server()).start());
  tearDown(() => server.stop());
  Map<String, dynamic> live([String? auth]) => {
    'key': 'k', 'host': '127.0.0.1', 'port': port, 'secure': false, 'auth': ?auth, //
  };

  test('one connection for all topics, and none when nobody listens', () async {
    final socket = LiveSocket(live()), heard = <String>[];
    final a = socket.listen('orders').listen((_) => heard.add('orders'));
    final b = socket.listen('_pages').listen((_) => heard.add('pages'));
    await until(() => server.names('pusher:subscribe').length == 2);
    expect(server.sockets, hasLength(1));

    server
      ..say('changed', channel: 'pixavel.orders', data: '[]')
      ..say('changed', channel: 'pixavel.unknown')
      ..say('pusher:ping');
    server.sockets.last.add('not json');
    await until(() => heard.isNotEmpty && server.heard.any((m) => m['event'] == 'pusher:pong'));
    expect(heard, ['orders']);

    await a.cancel();
    await until(() => server.names('pusher:unsubscribe').length == 1);
    await b.cancel();
    await until(() => server.sockets.last.readyState != WebSocket.open);

    final c = socket.listen('orders').listen((_) {});
    await until(() => server.sockets.length == 2);
    await c.cancel();
  });

  test('comes back after the server was gone, and says that something may be missed', () async {
    final heard = <String>[];
    final a = LiveSocket(live()).listen('orders').listen((_) => heard.add('orders'));
    await until(() => server.names('pusher:subscribe').isNotEmpty);
    await server.stop();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(heard, isEmpty);
    await (server = Server()).start(port);
    await until(() => server.names('pusher:subscribe').isNotEmpty);
    await until(() => heard.isNotEmpty);
    await a.cancel();
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('asks first whether it may listen to what is private', () async {
    final asked = <String>[];
    final socket = LiveSocket(
      live('broadcasting/auth'),
      authorize: (id, channel) async {
        asked.add('$id $channel');
        return channel.endsWith('7') ? 'k:signed' : null;
      },
    );
    final all = [
      for (final topic in const ['orders.7', 'orders.8', '_pages']) socket.listen(topic).listen((_) {}),
    ];
    await until(() => asked.length == 2 && server.names('pusher:subscribe').length == 2);
    expect(asked, ['1.1 private-pixavel.orders.7', '1.1 private-pixavel.orders.8']);
    expect(server.names('pusher:subscribe'), unorderedEquals(['private-pixavel.orders.7', 'pixavel._pages']));
    expect(server.heard.firstWhere((m) => '${m['data']}'.contains('orders.7'))['data']['auth'], 'k:signed');
    for (final one in all) {
      await one.cancel();
    }
  });
}
