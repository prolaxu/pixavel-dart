import 'dart:math';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/json.dart';
import '../core/scope.dart';
import 'node_view.dart';
import 'row_source.dart';

/// What a list or table asks for: where, and with what. Nothing is sent for a filter
/// that is empty.
({String path, Map<String, dynamic> query, int perPage}) questionOf(UiBuild b) {
  final url = b.node.props['url'];
  return (
    path: url == null ? '' : asUrl(url, b.scope),
    query: {
      for (final e in asMap(b.value('query')).entries)
        if (e.value != null && e.value != '') '${e.key}': e.value,
    },
    perPage: max(1, b.number('perPage')?.toInt() ?? 20),
  );
}

/// What stands below the rows: a failure, a spinner, the empty message or nothing.
Widget endOfRows(BuildContext context, UiBuild b, RowSource rows) {
  if (rows.failure case final failure?) {
    return b.host.buildMessage(context, failure, onRetry: rows.items.isEmpty ? rows.reload : rows.load);
  }
  if (rows.isStarting) return b.host.buildLoading(context);
  if (rows.items.isEmpty) return b.slot('empty') ?? b.host.buildMessage(context, b.host.word(UiWord.nothing));
  return rows.hasMore ? b.host.buildLoading(context) : const SizedBox.shrink();
}

/// A list loaded page by page, building only the rows on screen. A row already built is
/// used again as it is.
class RemoteList extends StatefulWidget {
  const RemoteList(this.b, {super.key});
  final UiBuild b;

  @override
  State<RemoteList> createState() => _RemoteListState();
}

class _RemoteListState extends State<RemoteList> {
  late final RowSource _rows;
  final Map<int, Widget> _built = {};
  int _version = 0;
  final _list = GlobalKey();

  UiBuild get b => widget.b;
  UiPageController get _page => b.scope.page;
  String get _id => b.string('id') ?? 'list';
  int get _columns => max(1, b.number('columns')?.toInt() ?? 1);

  @override
  void initState() {
    super.initState();
    _rows = RowSource(_page);
    _ask();
    _rows.addListener(_changed);
    _page.lists[_id] = _rows.refresh;
  }

  @override
  void didUpdateWidget(RemoteList old) {
    super.didUpdateWidget(old);
    _ask();
  }

  @override
  void dispose() {
    if (_page.lists[_id] == _rows.refresh) _page.lists.remove(_id);
    _rows.dispose();
    super.dispose();
  }

  void _ask() {
    final (:path, :query, :perPage) = questionOf(b);
    _rows.ask(path, query, perPage);
  }

  void _changed() => setState(() {
    if (_rows.version == _version) return;
    _version = _rows.version;
    _built.clear();
    if (_rows.isAnotherQuestion) _toTop();
  });

  void _toTop() {
    void visit(Element element) {
      if (element case StatefulElement(:final ScrollableState state)) {
        state.position.jumpTo(0);
      } else {
        element.visitChildren(visit);
      }
    }

    _list.currentContext?.visitChildElements(visit);
  }

  @override
  Widget build(BuildContext context) {
    final header = b.slot('header'), gap = EdgeInsets.only(bottom: b.space('gap')), columns = _columns;
    final before = header == null ? 0 : 1, lines = (_rows.items.length / columns).ceil();

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _rows.reload,
          child: ListView.builder(
            key: _list,
            reverse: b.flag('reverse'),
            padding: EdgeInsets.all(b.space('pad')),
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: before + lines + 1,
            itemBuilder: (context, i) {
              if (i < before) return Padding(padding: gap, child: header);
              final line = i - before;
              if (line == lines) return endOfRows(context, b, _rows);
              _rows.needNear(line * columns + columns - 1);
              return Padding(padding: gap, child: _line(line, columns));
            },
          ),
        ),
        if (_rows.isReloading && _rows.items.isNotEmpty)
          const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
      ],
    );
  }

  Widget _line(int line, int columns) {
    final from = line * columns, to = from + columns, count = _rows.items.length;
    if (_built[line] case final built?) return built;
    final made = columns == 1
        ? _item(line)
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: b.space('gap'),
            children: [for (var i = from; i < to; i++) Expanded(child: i < count ? _item(i) : const SizedBox.shrink())],
          );
    // A last line that is only half full may still get more.
    if (to <= count) _built[line] = made;
    return made;
  }

  Widget _item(int i) =>
      b.node.children.isEmpty ? const SizedBox.shrink() : b.template({'item': _rows.items[i], 'index': i});
}
