import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel_video/pixavel_video.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class AddonHost extends PixavelHost {
  AddonHost(this.body, this.plugins, {this.state = const {}});
  final Map body;
  final Map state;
  @override
  final List<PixavelPlugin> plugins;
  final sent = <String>[];
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async =>
      path.endsWith('manifest')
      ? const UiResponse(200, {
          'schema': 1,
          'pages': {'p': '1'},
        })
      : path.contains('pages/')
      ? UiResponse(200, {
          'schema': 1,
          'title': 'T',
          'state': state,
          'body': {
            'type': 'column',
            'children': [
              this.body,
              {
                'type': 'text',
                'props': {
                  'text': {r'$': 'state.out'},
                },
              },
            ],
          },
        })
      : const UiResponse(200, {'data': {}});
  @override
  Future<Map<String, Object?>?> upload(
    BuildContext context,
    UiFile file, {
    String? to,
    void Function(double done)? progress,
  }) async {
    final bytes = await file.read().expand((part) => part).toList();
    sent.add('$to ${bytes.length == file.length} ${bytes.length}');
    progress?.call(.5);
    return {'name': file.name, 'id': sent.length};
  }
}

Future<AddonHost> show(WidgetTester tester, Map body, PixavelPlugin plugin, {Map state = const {}}) async {
  final host = AddonHost(body, [plugin], state: {'out': '', ...state});
  await tester.pumpWidget(
    Pixavel(
      client: PixavelClient(host),
      child: const MaterialApp(home: PixavelPage('p')),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return host;
}

class FakePlayer extends VideoPlayerPlatform {
  final did = <String>[];
  bool isBroken = false;
  final _events = <int, StreamController<VideoEvent>>{};
  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    did.add('open ${options.dataSource.uri}');
    final events = _events[1] = StreamController<VideoEvent>();
    if (isBroken) {
      events.addError(PlatformException(code: 'x', message: 'no'));
    } else {
      events.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          size: const Size(400, 300),
          duration: const Duration(seconds: 9),
        ),
      );
    }
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> dispose(int playerId) async => did.add('dispose');
  @override
  Future<void> play(int playerId) async => did.add('play');
  @override
  Future<void> pause(int playerId) async => did.add('pause');
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
}

void main() {
  late FakePlayer player;
  setUp(() => VideoPlayerPlatform.instance = player = FakePlayer());
  Map video(String url) => {
    'type': 'video',
    'props': {'url': url, 'ratio': 1.7778},
  };

  testWidgets('nothing is loaded before somebody wants to see it', (tester) async {
    await show(tester, video('https://a.test/a.mp4'), const PixavelVideo());
    expect(player.did, isEmpty);
    await tester.tap(find.byIcon(Icons.play_circle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(player.did, ['open https://a.test/a.mp4', 'pause', 'play']);
    expect(tester.getSize(find.byType(AspectRatio).first).aspectRatio, closeTo(4 / 3, .01));
    await tester.pumpWidget(const SizedBox());
    // Cancelling a stream ends outside of the test's own clock.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    expect(player.did.last, 'dispose');
  });

  testWidgets('a video that cannot be had can be tried again', (tester) async {
    player.isBroken = true;
    await show(tester, video('https://a.test/a.mp4'), const PixavelVideo());
    await tester.tap(find.byIcon(Icons.play_circle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.replay), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an address that is none opens nothing', (tester) async {
    await show(tester, video('file:///etc/passwd'), const PixavelVideo());
    await tester.tap(find.byIcon(Icons.play_circle));
    await tester.pump();
    expect(player.did, isEmpty);
    expect(find.byIcon(Icons.replay), findsOneWidget);
  });
}
