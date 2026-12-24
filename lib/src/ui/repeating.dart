import 'package:flutter/material.dart';

import '../core/json.dart';
import '../core/scope.dart';
import 'fitted_row.dart';
import 'node_view.dart';
import 'sideways.dart';

/// One template per entry of a list in state.
///
/// A widget is kept as long as its entry is the same one, so a change in one row builds
/// that row and no other. A row that moves, because one above it went, takes along what
/// belongs to it: the cursor, and the mistakes that were pointed out.
class Each extends StatefulWidget {
  const Each(this.b, {super.key});
  final UiBuild b;

  @override
  State<Each> createState() => _EachState();
}

class _EachState extends State<Each> {
  List _items = const [];
  List<Widget> _rows = const [];
  List<Key> _keys = const [];
  UiScope? _scope;
  _Layout? _layout;

  @override
  Widget build(BuildContext context) {
    final b = widget.b, items = b.node.children.isEmpty ? const [] : asList(b.value('items'));
    final layout = Sideways.isAround(context)
        ? _Layout.sideways
        : b.string('layout') == 'wrap'
        ? _Layout.wrap
        : _Layout.column;
    final kept = identical(_scope, b.scope) && layout == _layout ? _rows : const <Widget>[];
    _keys = _follow(items);
    _rows = [
      for (final (i, item) in items.indexed)
        i < kept.length && _isSame(_items[i], item) && kept[i].key == _keys[i]
            ? kept[i]
            : _row(b, layout, i, item, _keys[i]),
    ];
    _items = items;
    _scope = b.scope;
    _layout = layout;
    return switch (layout) {
      _Layout.wrap => Wrap(
        spacing: b.space('gap'),
        runSpacing: b.space('gap'),
        crossAxisAlignment: WrapCrossAlignment.center,
        children: _rows,
      ),
      _Layout.sideways => FittedRow(align: CrossAxisAlignment.start, children: _rows),
      _Layout.column => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _rows,
      ),
    };
  }

  /// The key of every row, wherever it is now. State copies what it changes and nothing
  /// else, so an entry that only moved is still the same object.
  List<Key> _follow(List items) {
    if (items.length == _items.length) {
      var changed = 0;
      for (var i = 0; i < items.length && changed < 2; i++) {
        if (!identical(items[i], _items[i])) changed++;
      }
      // One row was edited, which is what happens at every key.
      if (changed < 2) return _keys;
    }
    final before = Map<Object?, List<int>>.identity();
    for (var i = _items.length - 1; i >= 0; i--) {
      (before[_items[i]] ??= []).add(i);
    }
    final keys = List<Key?>.filled(items.length, null), used = <int>{};
    for (final (i, item) in items.indexed) {
      final places = before[item];
      if (places == null || places.isEmpty) continue;
      final from = places.removeLast();
      keys[i] = _keys[from];
      used.add(from);
    }
    return [for (final (i, key) in keys.indexed) key ?? (i < _items.length && used.add(i) ? _keys[i] : UniqueKey())];
  }

  static bool _isSame(Object? a, Object? b) => identical(a, b) || (a is! Map && a is! List && a == b);

  static Widget _row(UiBuild b, _Layout layout, int i, Object? item, Key key) {
    final name = b.string('as') ?? 'item';
    final row = b.template(
      {name: item, 'index': i, if (name != 'item') '${name}_index': i},
      gap: layout != _Layout.column
          ? null
          : i == 0
          ? EdgeInsets.zero
          : b.gapBefore(Axis.vertical),
      key: key,
    );
    if (layout != _Layout.sideways) return row;
    return Padding(
      key: key,
      padding: i == 0 ? EdgeInsets.zero : b.gapBefore(Axis.horizontal),
      child: SidewaysItem(child: row),
    );
  }
}

enum _Layout { column, wrap, sideways }
