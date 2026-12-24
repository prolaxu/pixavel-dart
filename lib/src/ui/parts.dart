import 'dart:async';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/form.dart';
import '../core/json.dart';
import 'form_scope.dart';
import 'fitted_row.dart';
import 'node_view.dart';

/// What tabs and steps have in common: children of which one is shown. One is built when
/// first opened, and then keeps what was typed or loaded in it. A child with a condition
/// that does not hold is left out.
mixin _Parts<T extends StatefulWidget> on State<T>, UiParts<T> {
  final Set<int> _opened = {};
  UiForm? _form;

  UiBuild get b;

  /// The child on screen.
  int get shown;
  void go(int index);

  List<int> get visible => [
    for (final (i, child) in b.node.children.indexed)
      if (child.condition == null || truthy(child.condition!.eval(b.scope))) i,
  ];

  String label(int index) {
    final labels = asList(b.value('labels'));
    return index < labels.length ? asText(labels[index]) : '${index + 1}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_form == null) (_form = FormScope.of(context))?.addParts(this);
  }

  @override
  void dispose() {
    _form?.removeParts(this);
    super.dispose();
  }

  @override
  bool openAll() {
    final missing = [
      for (final i in visible)
        if (!_opened.contains(i) && b.node.children[i].edits) i,
    ];
    if (missing.isEmpty) return false;
    setState(() => _opened.addAll(missing));
    return true;
  }

  @override
  bool show(int index) {
    if (index == shown) return false;
    go(index);
    return true;
  }

  List<Widget> parts() {
    final children = b.children, now = shown, there = visible;
    _opened
      ..add(now)
      ..retainWhere(there.contains);
    return [
      for (final i in there)
        if (_opened.contains(i)) UiPart(key: ValueKey(i), index: i, isShown: i == now, child: children[i]),
    ];
  }
}

/// Parts of a page behind tabs.
class Tabs extends StatefulWidget {
  const Tabs(this.b, {super.key});
  final UiBuild b;

  @override
  State<Tabs> createState() => _TabsState();
}

class _TabsState extends State<Tabs> with TickerProviderStateMixin, UiParts, _Parts {
  late List<int> _visible = visible;
  late TabController _tabs = _controller(0);

  @override
  UiBuild get b => widget.b;

  @override
  int get shown => _visible.isEmpty ? 0 : _visible[_tabs.index];

  @override
  void go(int index) => _tabs.index = _visible.indexOf(index).clamp(0, _tabs.length - 1);

  TabController _controller(int index) =>
      TabController(length: _visible.length, initialIndex: index, vsync: this)..addListener(() => setState(() {}));

  @override
  void didUpdateWidget(Tabs old) {
    super.didUpdateWidget(old);
    final now = visible;
    if (now.length == _visible.length && now.every(_visible.contains)) return;
    // Stay with the tab that was open, wherever it is now.
    final open = shown;
    _tabs.dispose();
    _visible = now;
    final at = now.indexOf(open);
    _tabs = _controller(at < 0 ? 0 : at);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_visible.isEmpty) return const SizedBox.shrink();
    final all = parts();
    return Column(
      mainAxisSize: b.node.fills ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabBar(
          key: ObjectKey(_tabs),
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final i in _visible) Tab(text: label(i))],
        ),
        if (b.node.fills)
          Expanded(
            child: Stack(fit: StackFit.expand, children: all),
          )
        else
          ...all,
      ],
    );
  }
}

/// A form in steps. "Next" checks only the step it is on, the last button checks them all,
/// and a mistake the server finds opens the step it is in.
class Steps extends StatefulWidget {
  const Steps(this.b, {super.key});
  final UiBuild b;

  @override
  State<Steps> createState() => _StepsState();
}

class _StepsState extends State<Steps> with UiParts, _Parts {
  static const _wide = 600.0;

  final Map<int, GlobalKey> _keys = {};
  int _own = 0;
  bool _isBusy = false;

  /// How far the person has come. Up to there they may jump.
  int _reached = 0;

  @override
  UiBuild get b => widget.b;

  /// State counts from 1, as people do.
  @override
  int get shown {
    final wanted = b.node.model == null ? _own : (asNumber(b.model) ?? 1).toInt() - 1;
    final there = visible;
    return there.lastWhere((i) => i <= wanted, orElse: () => there.firstOrNull ?? 0);
  }

  @override
  void go(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (b.node.model == null) {
      setState(() => _own = index);
    } else {
      b.store(index + 1);
    }
    b.run('change', index + 1);
    _form?.partsChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(Scrollable.ensureVisible(context));
    });
  }

  @override
  bool get canGoBack => visible.isNotEmpty && shown != visible.first;

  @override
  void goBack() {
    final there = visible;
    go(there[there.indexOf(shown) - 1]);
  }

  /// To [target], or with null to the end of the form.
  Future<void> _forward(int? target) async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      final part = target == null ? null : _keys[shown]?.currentContext;
      if (!(await _form?.check(within: part) ?? true) || !mounted) return;
      target == null ? b.run('submit') : go(target);
    } finally {
      _isBusy = false;
    }
  }

  void _tap(int index) => index < shown ? go(index) : unawaited(_forward(index));

  @override
  Widget build(BuildContext context) {
    final there = visible;
    if (there.isEmpty) return const SizedBox.shrink();
    final now = shown, at = there.indexOf(now), isLast = at == there.length - 1, host = b.host;
    if (now > _reached) _reached = now;
    final isLoading = b.flag('loading');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, room) => room.maxWidth >= _wide ? _bar(context, there, at) : _line(context, there, at),
        ),
        const SizedBox(height: 16),
        for (final part in parts()) KeyedSubtree(key: _keys[(part as UiPart).index] ??= GlobalKey(), child: part),
        const SizedBox(height: 16),
        FittedRow(
          children: [
            if (at > 0) ...[
              TextButton(
                onPressed: isLoading ? null : goBack,
                child: Text(b.string('previous') ?? host.word(UiWord.previous)),
              ),
              const SizedBox(width: 8),
            ],
            Grow(
              child: FilledButton(
                onPressed: isLoading ? null : () => _forward(isLast ? null : there[at + 1]),
                child: isLoading
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(
                        isLast
                            ? b.string('done') ?? host.word(UiWord.done)
                            : b.string('next') ?? host.word(UiWord.next),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _line(BuildContext context, List<int> there, int at) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(b.host.stepText(at + 1, there.length), style: b.theme.text(context, 'caption')),
      Text(label(there[at]), style: b.theme.text(context, 'title')),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: (at + 1) / there.length,
        minHeight: 6,
        borderRadius: BorderRadius.circular(3),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    ],
  );

  Widget _bar(BuildContext context, List<int> there, int at) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, index) in there.indexed) ...[
            if (i > 0) SizedBox(width: 24, child: Divider(color: colors.outlineVariant)),
            TextButton(
              onPressed: i == at || index > _reached ? null : () => _tap(index),
              child: Row(
                spacing: 8,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: i <= at ? colors.primary : colors.surfaceContainerHighest,
                    foregroundColor: i <= at ? colors.onPrimary : colors.onSurfaceVariant,
                    child: i < at
                        ? const Icon(Icons.check, size: 14)
                        : Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                  ),
                  Text(label(index), style: TextStyle(color: i == at ? colors.primary : colors.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
