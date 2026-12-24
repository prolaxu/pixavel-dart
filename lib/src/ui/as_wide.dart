import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// For a piece that takes all the width there is and lays itself out by it. Around some
/// others, such as a dialog, Flutter first asks how wide a piece would like to be, which
/// such a piece cannot say: this answers that it is as wide as it may be.
class AsWide extends SingleChildRenderObjectWidget {
  const AsWide({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAsWide();
}

class _RenderAsWide extends RenderProxyBox {
  /// More than any screen.
  static const _wide = 10000.0;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _wide;

  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(const Size(_wide, 0));
}
