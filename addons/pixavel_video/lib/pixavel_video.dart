/// `Ui::video()` for Pixavel.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pixavel/pixavel.dart';
import 'package:video_player/video_player.dart';

class PixavelVideo extends PixavelPlugin {
  const PixavelVideo();

  @override
  Map<String, UiBuilder> get components => {
    // Another address is another video.
    'video': (b) => _Video(b, b.text('url'), key: ValueKey(b.text('url'))),
  };
}

class _Video extends StatefulWidget {
  const _Video(this.b, this.url, {super.key});
  final UiBuild b;
  final String url;

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  VideoPlayerController? _video;
  bool _isBroken = false, _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.b.flag('autoplay')) unawaited(_open());
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    super.dispose();
  }

  /// Nothing is loaded before somebody wants to see it: a page may have ten of these.
  Future<void> _open() async {
    final address = Uri.tryParse(widget.b.host.imageUrl(widget.url));
    if (_isLoading) return;
    if (address == null || !(address.isScheme('https') || address.isScheme('http'))) {
      return setState(() => _isBroken = true);
    }
    setState(() {
      _isLoading = true;
      _isBroken = false;
    });
    final video = VideoPlayerController.networkUrl(address);
    try {
      await video.initialize();
      if (!mounted) return unawaited(video.dispose());
      setState(() => _video = video);
      await video.play();
    } on Object {
      unawaited(video.dispose());
      if (mounted) {
        setState(() {
          _video = null;
          _isBroken = true;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b, video = _video, ratio = b.number('ratio') ?? 16 / 9;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: Colors.black,
        child: AspectRatio(
          aspectRatio: (video?.value.aspectRatio ?? ratio).clamp(.4, 4),
          child: video == null
              ? Center(
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : IconButton(
                          iconSize: 64,
                          color: Colors.white,
                          tooltip: b.host.word(_isBroken ? UiWord.retry : UiWord.show),
                          icon: Icon(_isBroken ? Icons.replay : Icons.play_circle),
                          onPressed: _open,
                        ),
                )
              : _Controls(video),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls(this.video);
  final VideoPlayerController video;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: video,
    builder: (context, now, _) => Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(video),
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => now.isPlaying ? video.pause() : video.play(),
            child: now.isPlaying ? null : const Center(child: Icon(Icons.play_circle, size: 64, color: Colors.white)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: VideoProgressIndicator(video, allowScrubbing: true, padding: const EdgeInsets.only(top: 16)),
        ),
      ],
    ),
  );
}
