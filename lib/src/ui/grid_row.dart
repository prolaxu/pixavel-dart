import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One line of a table that is wider than the screen, whose first cell stays in sight.
///
/// The whole table scrolls sideways as one piece. Each line then puts its first cell back
/// at the edge, which only paints it somewhere else: nothing is built or laid out again
/// while scrolling, and there are no two scroll views to keep together.
class GridRow extends MultiChildRenderObjectWidget {
  const GridRow({
    required this.widths,
    required this.scroll,
    required this.color,
    required this.line,
    required super.children,
    this.minHeight = 0,
    super.key,
  });

  /// One for each child.
  final List<double> widths;

  /// The sideways scrolling around the table.
  final ScrollController scroll;

  /// Behind the line, and behind the first cell as the others pass below it.
  final Color color;

  /// Under the line, and beside the first cell once something is below it.
  final Color line;
  final double minHeight;

  @override
  RenderGridRow createRenderObject(BuildContext context) =>
      RenderGridRow(widths, scroll, color, line, minHeight, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderGridRow renderObject) => renderObject
    ..widths = widths
    ..scroll = scroll
    ..minHeight = minHeight
    ..direction = Directionality.of(context)
    ..setColors(color, line);
}

class GridRowData extends ContainerBoxParentData<RenderBox> {}

class RenderGridRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, GridRowData>, RenderBoxContainerDefaultsMixin<RenderBox, GridRowData> {
  RenderGridRow(this._widths, this._scroll, this._color, this._line, this._minHeight, this._direction);

  List<double> _widths;
  set widths(List<double> value) {
    if (_same(value, _widths)) return;
    _widths = value;
    markNeedsLayout();
  }

  ScrollController _scroll;
  set scroll(ScrollController value) {
    if (value == _scroll) return;
    if (attached) {
      _scroll.removeListener(_scrolled);
      value.addListener(_scrolled);
    }
    _scroll = value;
    _scrolled();
  }

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  Color _color, _line;
  void setColors(Color color, Color line) {
    if (color == _color && line == _line) return;
    _color = color;
    _line = line;
    markNeedsPaint();
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! GridRowData) child.parentData = GridRowData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll.addListener(_scrolled);
  }

  @override
  void detach() {
    _scroll.removeListener(_scrolled);
    super.detach();
  }

  void _scrolled() {
    if (!hasSize || firstChild == null) return;
    _placeFirst();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  double get _scrolledBy => _scroll.hasClients && _scroll.position.hasPixels ? max(0, min(_scroll.offset, _most)) : 0;

  /// It never leaves the line, however far the scrolling bounces.
  double get _most => max(0, size.width - _widths.first);

  void _placeFirst() {
    final data = firstChild!.parentData! as GridRowData;
    final x = _direction == TextDirection.ltr ? _scrolledBy : _most - _scrolledBy;
    data.offset = Offset(x, data.offset.dy);
  }

  @override
  void performLayout() {
    final children = getChildrenAsList();
    var height = _minHeight;
    for (final (i, child) in children.indexed) {
      child.layout(BoxConstraints.tightFor(width: _widths[i]), parentUsesSize: true);
      height = max(height, child.size.height);
    }
    size = constraints.constrain(Size(_widths.fold(0, (sum, width) => sum + width), height));
    var x = 0.0;
    for (final (i, child) in children.indexed) {
      final left = _direction == TextDirection.ltr ? x : size.width - x - _widths[i];
      (child.parentData! as GridRowData).offset = Offset(left, (size.height - child.size.height) / 2);
      x += _widths[i];
    }
    if (children.isNotEmpty) _placeFirst();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _widths.fold(0, (sum, width) => sum + width);

  @override
  double computeMaxIntrinsicWidth(double height) => computeMinIntrinsicWidth(height);

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas, first = firstChild, background = Paint()..color = _color;
    canvas.drawRect(offset & size, background);
    if (first == null) return;
    var child = childAfter(first);
    while (child != null) {
      context.paintChild(child, offset + (child.parentData! as GridRowData).offset);
      child = childAfter(child);
    }
    final x = (first.parentData! as GridRowData).offset.dx, edge = Paint()..color = _line;
    final under = Rect.fromLTWH(offset.dx + x, offset.dy, _widths.first, size.height);
    if (_scrolledBy > 0) {
      context.canvas.drawRect(under, background);
      final side = _direction == TextDirection.ltr ? under.right - 1 : under.left;
      context.canvas.drawRect(Rect.fromLTWH(side, under.top, 1, under.height), edge);
    }
    context.paintChild(first, offset + (first.parentData! as GridRowData).offset);
    context.canvas.drawRect(Rect.fromLTWH(offset.dx, offset.dy + size.height - 1, size.width, 1), edge);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final first = firstChild;
    if (first == null) return false;
    final x = (first.parentData! as GridRowData).offset.dx;
    // What is below the first cell cannot be touched.
    if (position.dx >= x && position.dx < x + _widths.first) {
      return result.addWithPaintOffset(
        offset: (first.parentData! as GridRowData).offset,
        position: position,
        hitTest: (result, at) => first.hitTest(result, position: at),
      );
    }
    return defaultHitTestChildren(result, position: position);
  }
}
