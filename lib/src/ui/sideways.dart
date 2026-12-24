import 'package:flutter/material.dart';

import 'fitted_row.dart';

/// Pieces next to each other that go on past the edge of the screen.
///
/// Every one of them is as wide as it needs, up to most of the screen so that the next one
/// shows, or exactly [itemWidth]. The entries of an `each` count one by one.
class Sideways extends StatelessWidget {
  const Sideways({required this.children, this.itemWidth, super.key});

  final double? itemWidth;
  final List<Widget> children;

  /// Whether the widgets built here stand directly in a [Sideways].
  static bool isAround(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SidewaysScope>()?.isOpen ?? false;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: _SidewaysScope(
      isOpen: true,
      itemWidth: itemWidth,
      child: FittedRow(align: CrossAxisAlignment.start, children: children),
    ),
  );
}

/// One entry of a [Sideways].
class SidewaysItem extends StatelessWidget {
  const SidewaysItem({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = context.dependOnInheritedWidgetOfExactType<_SidewaysScope>()?.itemWidth;
    // What is inside stands in this entry and not in the row any more.
    final inside = _SidewaysScope(isOpen: false, itemWidth: null, child: child);
    return width != null
        ? SizedBox(width: width, child: inside)
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
            child: IntrinsicWidth(child: inside),
          );
  }
}

class _SidewaysScope extends InheritedWidget {
  const _SidewaysScope({required this.isOpen, required this.itemWidth, required super.child});

  final bool isOpen;
  final double? itemWidth;

  @override
  bool updateShouldNotify(_SidewaysScope old) => isOpen != old.isOpen || itemWidth != old.itemWidth;
}
