import 'dart:math';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/actions.dart';
import '../core/definition.dart';
import '../core/expr.dart';
import '../core/form.dart';
import '../core/scope.dart';
import 'components.dart';
import 'fitted_row.dart';
import 'form_scope.dart';
import 'theme.dart';

/// Draws one node, and redraws it alone when state it reads changes.
///
/// Two things keep that cheap. A node that reads no state never listens to anything, and
/// the child widgets are kept between builds, so Flutter stops at this node instead of
/// walking everything below it.
class NodeView extends StatefulWidget {
  const NodeView(this.node, this.scope, {this.gap, this.within, super.key});

  final UiNode node;
  final UiScope scope;

  /// Space to the sibling before it. Held here so that a hidden node leaves none. Zero is
  /// for one that may get a gap later, when it moves: what is inside it then stays alive.
  final EdgeInsets? gap;

  /// The direction of the row or column this is directly in, if it is in one.
  final Axis? within;

  @override
  State<NodeView> createState() => _NodeViewState();
}

class _NodeViewState extends State<NodeView> {
  final Map<String, List<Widget>> _kept = {};
  String? _model;
  List<String> _watched = const [];

  /// A tap is still being worked on; another one in that time is a mistake.
  bool _busy = false;

  UiPageController get _page => widget.scope.page;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(NodeView old) {
    super.didUpdateWidget(old);
    if (identical(old.node, widget.node) && identical(old.scope, widget.scope)) return;
    old.scope.page.unwatch(_watched, _redraw);
    _kept.clear();
    _listen();
  }

  @override
  void dispose() {
    _page.unwatch(_watched, _redraw);
    super.dispose();
  }

  void _listen() {
    final model = widget.node.model;
    _model = model == null ? null : asText(model.eval(widget.scope));
    _watched = [
      ...widget.node.watches,
      if (_model != null) ...[_model!, 'state.errors'],
    ];
    _page.watch(_watched, _redraw);
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  Future<void> _run(String event, Map<String, Object?> names) async {
    final actions = widget.node.on[event];
    if (actions == null || (_busy && event == 'tap')) return;
    _busy = event == 'tap';
    try {
      await runActions(actions, widget.scope.child(names));
    } finally {
      if (event == 'tap') _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node, scope = widget.scope;
    if (node.condition case final condition? when !truthy(condition.eval(scope))) return const SizedBox.shrink();

    final builder = _page.registry.components[node.type];
    if (builder == null) return _unknown(node);

    final b = UiBuild._(context, this);
    Widget child = builder(b);
    if (widget.gap case final gap?) child = Padding(padding: gap, child: child);
    if (!_expands(b)) return child;
    return widget.within == Axis.horizontal ? Grow(child: child) : Expanded(child: child);
  }

  bool _expands(UiBuild b) => switch (widget.within) {
    null => false,
    Axis.vertical => widget.node.fills || b.flag('grow'),
    Axis.horizontal => widePieces.contains(widget.node.type) || b.flag('grow'),
  };

  Widget _unknown(UiNode node) {
    if (node.fallback case final fallback?) {
      return NodeView(fallback, widget.scope, gap: widget.gap, within: widget.within);
    }
    // Loud while developing, silent for a person whose app is older than the page.
    return kDebugMode
        ? ColoredBox(color: const Color(0x33FF0000), child: Text('Pixavel: no piece "${node.type}"'))
        : const SizedBox.shrink();
  }
}

/// What a builder gets: the node's values, already worked out for this moment.
class UiBuild {
  UiBuild._(this.context, this._view);

  final BuildContext context;
  final _NodeViewState _view;

  UiNode get node => _view.widget.node;
  UiScope get scope => _view.widget.scope;
  PixavelHost get host => scope.page.host;
  PixavelTheme get theme => host.theme;

  Object? value(String name) => node.props[name]?.eval(scope);

  String? string(String name) => switch (value(name)) {
    null => null,
    final value => asText(value),
  };

  /// The same, with nothing given and nothing in it both as ''.
  String text(String name) => string(name) ?? '';

  bool flag(String name) => truthy(value(name));

  double? number(String name) => asNumber(value(name))?.toDouble();

  /// A width, height or the like. What cannot be one is left out, and none is bigger than
  /// a big screen.
  double? size(String name) => switch (number(name)) {
    final size? when size >= 0 && !size.isNaN => min(size, _biggest),
    _ => null,
  };

  static const _biggest = 5000.0, _widestGap = 200.0;

  double space(String name) => min(theme.space(string(name)), _widestGap);

  Color? tone([String name = 'tone']) => switch (string(name)) {
    null => null,
    final tone => theme.tone(context, tone),
  };

  IconData? icon([String name = 'icon']) => switch (string(name)) {
    null => null,
    final icon => scope.page.registry.icons[icon],
  };

  /// What the control holds now.
  Object? get model => _view._model == null ? null : scope.page.read(_view._model!);

  /// The page's form, or the popup's.
  UiForm? get form => FormScope.of(context);

  /// Stores a new value, forgets the server's complaint about the old one, and runs the
  /// node's `change` actions.
  void change(Object? value) {
    final path = _view._model;
    if (path == null) return;
    scope.page.write(path, value);
    scope.page.forgetMistake(path);
    if (_view.mounted) form?.touch(path);
    run('change', value);
  }

  /// Only stores it: nobody typed this.
  void store(Object? value) {
    if (_view._model case final path?) scope.page.write(path, value);
  }

  /// What the server said about this field, from a 422.
  String? get error => switch (_view._model) {
    null => null,
    final path => switch (scope.page.mistakes[scope.page.mistakeKey(path)]) {
      [final first, ...] => asText(first),
      final String message => message,
      _ => null,
    },
  };

  bool has(String event) => node.on[event]?.isNotEmpty ?? false;

  void run(String event, [Object? payload]) => _view._run(event, {'event': payload});

  /// The same for one entry of many, which the steps read by these names.
  void runFor(String event, Map<String, Object?> names) => _view._run(event, names);

  /// A callback for [event], or null when the page does nothing on it, which is how
  /// Flutter's own buttons know that they are off.
  VoidCallback? on(String event) => has(event) ? () => run(event) : null;

  List<Widget> get children => _view._kept['children'] ??= [for (final child in node.children) NodeView(child, scope)];

  /// The children of a row or column, each keeping its own distance from the one before.
  List<Widget> childrenIn(Axis axis) => _view._kept['children'] ??= [
    for (final (i, child) in node.children.indexed)
      NodeView(child, scope, within: axis, gap: i == 0 ? null : gapBefore(axis)),
  ];

  EdgeInsets gapBefore(Axis axis) => axis == Axis.vertical
      ? EdgeInsets.only(top: space('gap'))
      : EdgeInsetsDirectional.only(start: space('gap')).resolve(Directionality.of(context));

  /// The first [child], with more names to read: a template for one of many. Keep the
  /// widget while the entry is the same, and Flutter will not build it again.
  Widget template(Map<String, Object?> names, {int child = 0, EdgeInsets? gap, Key? key}) =>
      NodeView(node.children[child], scope.child(names), gap: gap, key: key);

  /// This package's own version of the piece, for a replacement that only adds to it.
  Widget builtIn() => builtInComponents[node.type]?.call(this) ?? const SizedBox.shrink();

  /// A named part, such as a tile's `leading`.
  Widget? slot(String name) => switch (node.slots[name]) {
    [final first, ...] => (_view._kept['slot $name'] ??= [NodeView(first, scope)]).first,
    _ => null,
  };
}
