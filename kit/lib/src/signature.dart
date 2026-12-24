import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pixavel/pixavel.dart';

/// `Ui::signature()`: somebody writes with a finger, and it goes to the server as a PNG,
/// black on white in any theme.
class SignatureInput extends StatelessWidget {
  const SignatureInput(this.b, {super.key});
  final UiBuild b;

  Future<void> _sign(BuildContext context) async {
    final png = await showDialog<List<int>>(context: context, builder: (_) => _Pad(b.host));
    if (png == null || !context.mounted) return;
    final kept = await b.host.upload(context, UiFile.bytes('signature.png', png), to: b.string('to'));
    if (kept != null && context.mounted) b.change(kept);
  }

  @override
  Widget build(BuildContext context) {
    final isSigned = truthy(b.model);
    return UiControl(
      b,
      isBox: false,
      builder: (decoration, changed) => InputDecorator(
        decoration: decoration,
        child: FittedRow(
          children: [
            if (isSigned) ...[
              Icon(Icons.check_circle, color: b.theme.tone(context, 'success')),
              const SizedBox(width: 8),
            ],
            OutlinedButton.icon(
              onPressed: decoration.enabled ? () => _sign(context) : null,
              icon: const Icon(Icons.draw, size: 18),
              label: Text(b.host.word(isSigned ? UiWord.retry : UiWord.add)),
            ),
            if (isSigned)
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: b.host.word(UiWord.remove),
                onPressed: decoration.enabled ? () => changed(null) : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Pad extends StatefulWidget {
  const _Pad(this.host);
  final PixavelHost host;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  final _lines = ValueNotifier<List<List<Offset>>>(const []);
  Size _size = Size.zero;

  @override
  void dispose() {
    _lines.dispose();
    super.dispose();
  }

  void _add(Offset at) => _lines.value = [
    ..._lines.value.take(_lines.value.length - 1),
    [..._lines.value.last, at],
  ];

  Future<void> _done() async {
    // Three times as sharp as the pad, which is enough to print.
    const scale = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawRect(Offset.zero & _size, Paint()..color = Colors.white);
    _Ink(_lines).paint(canvas, _size);
    final picture = recorder.endRecording();
    final image = await picture.toImage((_size.width * scale).ceil(), (_size.height * scale).ceil());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (mounted) Navigator.of(context).pop(png!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    contentPadding: const EdgeInsets.all(16),
    content: SizedBox(
      width: 480,
      height: 220,
      child: LayoutBuilder(
        builder: (context, limits) {
          _size = limits.biggest;
          return GestureDetector(
            onPanStart: (at) => _lines.value = [
              ..._lines.value,
              [at.localPosition],
            ],
            onPanUpdate: (at) => _add(at.localPosition),
            // The dot on an i.
            onTapUp: (at) => _lines.value = [
              ..._lines.value,
              [at.localPosition],
            ],
            child: ClipRect(
              child: ColoredBox(
                color: Colors.white,
                child: CustomPaint(painter: _Ink(_lines), size: Size.infinite),
              ),
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(widget.host.word(UiWord.no))),
      ValueListenableBuilder(
        valueListenable: _lines,
        builder: (context, lines, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: lines.isEmpty ? null : () => _lines.value = const [],
              child: Text(widget.host.word(UiWord.remove)),
            ),
            FilledButton(onPressed: lines.isEmpty ? null : _done, child: Text(widget.host.word(UiWord.done))),
          ],
        ),
      ),
    ],
  );
}

class _Ink extends CustomPainter {
  _Ink(this.lines) : super(repaint: lines);
  final ValueNotifier<List<List<Offset>>> lines;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final line in lines.value) {
      if (line.length == 1) {
        canvas.drawCircle(line.first, 1.5, Paint()..color = Colors.black);
      } else {
        canvas.drawPath(Path()..addPolygon(line, false), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Ink old) => lines != old.lines;
}
