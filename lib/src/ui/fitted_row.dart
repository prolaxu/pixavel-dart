import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A row that never runs over its edge.
///
/// Flutter's own gives a child all the width it asks for, and a long name then pushes the
/// rest off the screen. Whoever writes a page on a server cannot see that happen. Here the
/// children have the width they ask for as long as there is room, and when there is not,
/// the widest give way first. A [Grow] takes what is left, and [_growShare] of the row is
/// kept for it whatever the others want, or less if it is only a short text.
class FittedRow extends MultiChildRenderObjectWidget {
  const FittedRow({required super.children, this.align = CrossAxisAlignment.center, this.line = 0, super.key});

  /// Start, center, end or stretch.
  final CrossAxisAlignment align;

  /// With [CrossAxisAlignment.start], what is lower than this stands in the middle of it.
  final double line;

  @override
  RenderFittedRow createRenderObject(BuildContext context) => RenderFittedRow(align, line, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderFittedRow renderObject) => renderObject
    ..align = align
    ..line = line
    ..direction = Directionality.of(context);
}

/// Marks a child of a [FittedRow] that takes the width the others leave.
class Grow extends ParentDataWidget<FittedRowData> {
  const Grow({required super.child, super.key});

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as FittedRowData;
    if (data.grows) return;
    data.grows = true;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => FittedRow;
}

class FittedRowData extends ContainerBoxParentData<RenderBox> {
  bool grows = false;
}

const _growShare = 0.4;

class RenderFittedRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FittedRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FittedRowData> {
  RenderFittedRow(this._align, this._line, this._direction);

  CrossAxisAlignment _align;
  set align(CrossAxisAlignment value) {
    if (value == _align) return;
    _align = value;
    markNeedsLayout();
  }

  double _line;
  set line(double value) {
    if (value == _line) return;
    _line = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FittedRowData) child.parentData = FittedRowData();
  }

  static bool _grows(RenderBox child) => (child.parentData! as FittedRowData).grows;

  /// The size of each child and of the row, with [measure] doing the work: for real, or
  /// dry when only the outcome is wanted.
  (List<Size>, Size) _fit(BoxConstraints constraints, Size Function(RenderBox, BoxConstraints) measure) {
    final children = getChildrenAsList(), sizes = List.filled(children.length, Size.zero);
    final growing = children.where(_grows).length, width = constraints.maxWidth;
    BoxConstraints within(double width) => BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight);

    for (final (i, child) in children.indexed) {
      if (_grows(child)) continue;
      sizes[i] = measure(child, within(width));
    }

    var used = sizes.fold(0.0, (sum, size) => sum + size.width);
    if (used > width || (growing > 0 && used > width * (1 - _growShare))) {
      final room = width - _kept(children.where(_grows), width);
      final most = _widest([
        for (final (i, child) in children.indexed)
          if (!_grows(child)) sizes[i].width,
      ], room);
      for (final (i, child) in children.indexed) {
        if (!_grows(child) && sizes[i].width > most) sizes[i] = measure(child, within(most));
      }
      used = sizes.fold(0.0, (sum, size) => sum + size.width);
    }

    for (final (i, child) in children.indexed) {
      if (!_grows(child)) continue;
      // Without an edge there is nothing to share, so it is as wide as it would like.
      final share = width.isFinite ? max(0.0, width - used) / growing : child.getMaxIntrinsicWidth(double.infinity);
      sizes[i] = measure(child, within(share).tighten(width: share));
    }

    final total = sizes.fold(0.0, (sum, size) => sum + size.width);
    final height = sizes.fold(0.0, (most, size) => max(most, size.height));
    final size = constraints.constrain(Size(total, height));
    if (_align == CrossAxisAlignment.stretch) {
      for (final (i, child) in children.indexed) {
        sizes[i] = measure(child, BoxConstraints.tightFor(width: sizes[i].width, height: size.height));
      }
    }
    return (sizes, size);
  }

  /// What the growing ones cannot do without. Only a text is asked, because asking costs
  /// a layout and some pieces cannot answer.
  static double _kept(Iterable<RenderBox> growing, double width) {
    final most = width * _growShare;
    var sum = 0.0;
    for (final child in growing) {
      RenderObject? inner = child;
      while (inner is RenderProxyBox || inner is RenderShiftedBox) {
        inner = (inner! as RenderObjectWithChildMixin).child;
      }
      sum += inner is RenderParagraph ? child.getMaxIntrinsicWidth(double.infinity) : most;
    }
    return min(sum, most);
  }

  /// The most that any one may have so that together they fit in [room].
  static double _widest(List<double> widths, double room) {
    widths.sort();
    var left = room;
    for (final (i, width) in widths.indexed) {
      final share = left / (widths.length - i);
      if (width >= share) return share;
      left -= width;
    }
    return double.infinity;
  }

  @override
  void performLayout() {
    final (sizes, all) = _fit(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    size = all;

    var x = 0.0;
    for (final (i, child) in getChildrenAsList().indexed) {
      final free = size.height - sizes[i].height;
      final y = switch (_align) {
        CrossAxisAlignment.center => free / 2,
        CrossAxisAlignment.end => free,
        _ => max(0.0, (min(_line, size.height) - sizes[i].height) / 2),
      };
      final left = _direction == TextDirection.ltr ? x : size.width - x - sizes[i].width;
      (child.parentData! as FittedRowData).offset = Offset(left, y);
      x += sizes[i].width;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _fit(constraints, (child, constraints) => child.getDryLayout(constraints)).$2;

  double _sum(double Function(RenderBox) width) => getChildrenAsList().fold(0, (sum, child) => sum + width(child));

  @override
  double computeMinIntrinsicWidth(double height) => _sum((child) => child.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) => _sum((child) => child.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
