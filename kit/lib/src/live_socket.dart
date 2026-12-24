import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Hears from Laravel Reverb, Pusher, or anything else that speaks Pusher's protocol.
///
/// There is one connection for all topics, only while somebody listens. When it is lost it
/// is made again, first soon and then less and less often, and every topic then has an
/// event, as nobody knows what was missed.
class LiveSocket {
  LiveSocket(this.live, {this.authorize, WebSocketChannel Function(Uri address)? connect})
    : _connect = connect ?? WebSocketChannel.connect;

  /// The `live` part of the server's manifest.
  final Map<String, dynamic> live;

  /// Asks the server whether this phone may listen to a private channel. Null for no.
  final Future<String?> Function(String socketId, String channel)? authorize;
  final WebSocketChannel Function(Uri address) _connect;

  final Map<String, StreamController<void>> _topics = {};
  WebSocketChannel? _socket;
  String? _socketId;
  Timer? _again, _silence;
  int _attempts = 0;
  bool _wasConnected = false;
  static final _random = Random();

  bool get _isPrivate => live['auth'] is String;

  Stream<void> listen(String topic) {
    // What everybody may know, such as that there are new pages, has a name with a line.
    final channel = '${_isPrivate && !topic.startsWith('_') ? 'private-' : ''}pixavel.$topic';
    return (_topics[channel] ??= StreamController.broadcast(
      onListen: () => _socket == null ? _open() : unawaited(_subscribe(channel)),
      onCancel: () {
        _topics.remove(channel);
        if (_topics.isEmpty) {
          _close();
        } else if (_socketId != null) {
          _send('pusher:unsubscribe', {'channel': channel});
        }
      },
    )).stream;
  }

  void _open() {
    _again?.cancel();
    final address = Uri(
      scheme: live['secure'] == false ? 'ws' : 'wss',
      host: '${live['host']}',
      port: live['port'] is int ? live['port'] as int : null,
      path: '/app/${live['key']}',
      queryParameters: const {'protocol': '7', 'client': 'pixavel', 'version': '1'},
    );
    final socket = _socket = _connect(address);
    // The stream ends as well, and that is where it is tried again.
    socket.ready.ignore();
    socket.stream.listen(
      (message) {
        if (socket == _socket) _hear(message);
      },
      onError: (_) {},
      onDone: () {
        if (socket == _socket) _lost();
      },
    );
    _expect(const Duration(seconds: 20));
  }

  void _hear(Object? message) {
    final Map event;
    try {
      event = jsonDecode('$message') as Map;
    } on Object {
      return;
    }
    switch (event['event']) {
      case 'pusher:connection_established':
        final data = _data(event);
        _socketId = '${data['socket_id']}';
        _attempts = 0;
        _patience = Duration(seconds: (data['activity_timeout'] as num? ?? 120).toInt() + 30);
        for (final channel in _topics.keys.toList()) {
          unawaited(_subscribe(channel));
        }
        if (_wasConnected) _tellAll();
        _wasConnected = true;
      case 'pusher:ping':
        _send('pusher:pong', const {});
      case 'pusher:error':
        debugPrint('Pixavel: the live server says ${event['data']}');
      case 'changed':
        _topics[event['channel']]?.add(null);
    }
    _expect(_patience);
  }

  Duration _patience = const Duration(seconds: 150);

  /// A phone that changed from Wi-Fi to mobile hears nothing, not even that it is gone.
  void _expect(Duration within) {
    _silence?.cancel();
    _silence = Timer(within * .6, () {
      if (_socketId == null) return _lost();
      _send('pusher:ping', const {});
      _silence = Timer(within * .4, _lost);
    });
  }

  Future<void> _subscribe(String channel) async {
    final id = _socketId;
    if (id == null) return;
    String? auth;
    if (channel.startsWith('private-')) {
      auth = await authorize?.call(id, channel);
      if (auth == null) {
        debugPrint('Pixavel: the server does not let this person listen to $channel.');
        return;
      }
      // Meanwhile the page may have closed, or the connection.
      if (id != _socketId || !_topics.containsKey(channel)) return;
    }
    _send('pusher:subscribe', {'channel': channel, 'auth': ?auth});
  }

  void _tellAll() {
    for (final topic in _topics.values.toList()) {
      topic.add(null);
    }
  }

  void _lost() {
    _drop();
    if (_topics.isEmpty) return;
    // Not all phones at the same moment, when it was the server that went.
    final seconds = min(60, 1 << min(_attempts++, 6)) * (.5 + _random.nextDouble());
    _again = Timer(Duration(milliseconds: (seconds * 1000).round()), _open);
  }

  void _close() {
    _drop();
    _attempts = 0;
    _wasConnected = false;
  }

  void _drop() {
    _again?.cancel();
    _silence?.cancel();
    final socket = _socket;
    _socket = _socketId = null;
    unawaited(socket?.sink.close().catchError((_) => null));
  }

  void _send(String event, Map<String, Object?> data) => _socket?.sink.add(jsonEncode({'event': event, 'data': data}));

  static Map _data(Map event) => switch (event['data']) {
    final Map data => data,
    final String text => jsonDecode(text) as Map,
    _ => const {},
  };
}
