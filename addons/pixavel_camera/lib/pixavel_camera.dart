/// `Ui::photo()` for Pixavel: taken here and now, or chosen, and sent to the server.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pixavel/pixavel.dart';

class PixavelCamera extends PixavelPlugin {
  /// Photos are made no larger than [maxSide] pixels, as one from a new phone has ten
  /// megabytes.
  const PixavelCamera({
    this.maxSide = 2000,
    this.quality = 85,
    this.takeLabel = 'Take a photo',
    this.chooseLabel = 'Choose a photo',
  });

  final double maxSide;
  final int quality;
  final String takeLabel, chooseLabel;

  @override
  Map<String, UiBuilder> get components => {'photo': (b) => _Photo(b, this)};
}

class _Photo extends StatefulWidget {
  const _Photo(this.b, this.plugin);
  final UiBuild b;
  final PixavelCamera plugin;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  double? _done;

  /// What was just taken, by what the page keeps of it: the server may have no address yet.
  final Map<Object, Uint8List> _taken = Map.identity();

  Future<void> _add(ImageSource from, ValueChanged<Object?> changed) async {
    final b = widget.b, plugin = widget.plugin, isMultiple = b.flag('multiple');
    setState(() => _done = 0);
    try {
      final photo = await ImagePicker().pickImage(
        source: from,
        maxWidth: plugin.maxSide,
        maxHeight: plugin.maxSide,
        imageQuality: plugin.quality,
      );
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      final kept = await b.host.upload(
        context,
        UiFile.bytes(photo.name, bytes),
        to: b.string('to'),
        progress: (done) {
          if (mounted) setState(() => _done = done);
        },
      );
      if (kept == null || !mounted) return;
      _taken[kept] = bytes;
      changed(isMultiple ? [..._photos(b.model), kept] : kept);
    } on Object catch (error, stack) {
      // Most often the person has not allowed the camera.
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'pixavel_camera'));
      if (mounted) b.host.toast(context, b.host.word(UiWord.failed), 'danger');
    } finally {
      if (mounted) setState(() => _done = null);
    }
  }

  static List<Object?> _photos(Object? model) => model is List ? model : [if (truthy(model)) model];

  static bool get _hasCamera =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Widget _picture(Object? photo) {
    if (_taken[photo] case final bytes?) return Image.memory(bytes, fit: BoxFit.cover);
    final url = photo is Map ? photo['url'] : null;
    const none = Icon(Icons.image_outlined);
    return url is String
        ? Image.network(widget.b.host.imageUrl(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => none)
        : none;
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b, photos = _photos(b.model), isMultiple = b.flag('multiple'), done = _done;
    return UiControl(
      b,
      isBox: false,
      builder: (decoration, changed) {
        final mayAdd = decoration.enabled && done == null;
        return InputDecorator(
          decoration: decoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (photos.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (i, photo) in photos.indexed)
                      SizedBox.square(
                        dimension: 96,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(borderRadius: BorderRadius.circular(8), child: _picture(photo)),
                            Align(
                              alignment: AlignmentDirectional.topEnd,
                              child: IconButton.filledTonal(
                                iconSize: 16,
                                tooltip: b.host.word(UiWord.remove),
                                icon: const Icon(Icons.close),
                                onPressed: decoration.enabled
                                    ? () => changed(isMultiple ? ([...photos]..removeAt(i)) : null)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              if (photos.isEmpty || isMultiple)
                Wrap(
                  spacing: 8,
                  children: [
                    if (_hasCamera)
                      OutlinedButton.icon(
                        onPressed: mayAdd ? () => _add(ImageSource.camera, changed) : null,
                        icon: const Icon(Icons.photo_camera, size: 18),
                        label: Text(widget.plugin.takeLabel),
                      ),
                    OutlinedButton.icon(
                      onPressed: mayAdd ? () => _add(ImageSource.gallery, changed) : null,
                      icon: const Icon(Icons.photo_library, size: 18),
                      label: Text(widget.plugin.chooseLabel),
                    ),
                  ],
                ),
              if (done != null) LinearProgressIndicator(value: done == 0 ? null : done),
            ],
          ),
        );
      },
    );
  }
}
