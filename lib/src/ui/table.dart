import 'dart:math';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/json.dart';
import '../core/state.dart';
import 'fitted_row.dart';
import 'grid_row.dart';
import 'node_view.dart';
import 'remote_list.dart';
import 'row_source.dart';

typedef _Column = ({String label, String? sort, double? width, bool isEnd});

/// Rows and columns, from an endpoint or from a list in state.
///
/// The headings and the first column stay in sight. Tapping a heading sorts: the server
/// does it for an endpoint, and this does it for a list in state. On a screen too narrow
/// for the columns, every row becomes a card.
class DataGrid extends StatefulWidget {
  const DataGrid(this.b, {super.key});
  final UiBuild b;

  @override
  State<DataGrid> createState() => _DataGridState();
}

class _DataGridState extends State<DataGrid> {
  static const _narrow = 480.0, _rowHeight = 52.0, _check = 48.0;

  /// For a column that does not say how wide it is.
  static const _firstWidth = 168.0, _width = 120.0;

  /// What it may shrink to when everything fits on the screen then.
  static const _least = 88.0;

  /// Null for a table of what is in state already.
  RowSource? _rows;
  final _sideways = ScrollController(), _down = ScrollController();

  /// How many rows of a list in state are shown. All of them have to be built, on screen
  /// or not, as the page around them scrolls.
  late int _shown = _step;
  int get _step => max(1, b.number('perPage')?.toInt() ?? 100);

  /// The cells of each row by its position, as long as the row is the same.
  final Map<int, ({Object? item, List<Widget> cells})> _built = {};
  int _version = 0;

  /// A field, with a minus in front to begin with the highest.
  late String? _sort = b.string('sort');

  UiBuild get b => widget.b;
  String get _id => b.string('id') ?? 'table';
  bool get _selects => b.node.model != null;

  @override
  void initState() {
    super.initState();
    if (b.node.props['url'] == null) return;
    final page = b.scope.page, rows = _rows = RowSource(page);
    _ask();
    rows.addListener(_changed);
    page.lists[_id] = rows.refresh;
  }

  @override
  void didUpdateWidget(DataGrid old) {
    super.didUpdateWidget(old);
    if (_rows != null) _ask();
  }

  @override
  void dispose() {
    final page = b.scope.page, rows = _rows;
    if (rows != null) {
      if (page.lists[_id] == rows.refresh) page.lists.remove(_id);
      rows.dispose();
    }
    _sideways.dispose();
    _down.dispose();
    super.dispose();
  }

  void _ask() {
    final sort = _sort;
    final (:path, :query, :perPage) = questionOf(b);
    final order = sort == null || sort.isEmpty
        ? const <String, dynamic>{}
        : b.host.sortQuery(sort.replaceFirst('-', ''), descending: sort.startsWith('-'));
    _rows!.ask(path, {...query, ...order}, perPage);
  }

  void _changed() => setState(() {
    final rows = _rows!;
    if (rows.version == _version) return;
    _version = rows.version;
    if (rows.isAnotherQuestion && _down.hasClients) _down.jumpTo(0);
  });

  /// Up, then down, then as it was at first.
  void _sortBy(String field) => setState(() {
    _sort = _sort == field
        ? '-$field'
        : _sort == '-$field'
        ? null
        : field;
    if (_rows != null) _ask();
  });

  late final String _key = b.string('key') ?? 'id';
  Object? _idOf(Object? item) => asMap(item)[_key];

  Set<String> get _chosen => {for (final id in asList(b.model)) asText(id)};

  void _choose(Object? item) {
    final id = _idOf(item), text = asText(id), before = asList(b.model);
    final others = [
      for (final other in before)
        if (asText(other) != text) other,
    ];
    b.change(others.length < before.length ? others : [...before, id]);
  }

  /// Every row that is here, or none at all.
  void _chooseAll(List items) {
    final chosen = _chosen;
    final others = [
      for (final item in items)
        if (!chosen.contains(asText(_idOf(item)))) _idOf(item),
    ];
    b.change(others.isEmpty ? const <Object?>[] : [...asList(b.model), ...others]);
  }

  List<_Column> get _columns => [
    for (final column in asMaps(b.value('columns')).take(b.node.children.length))
      (
        label: asText(column['label']),
        sort: column['sort'] == null ? null : asText(column['sort']),
        width: switch (asNumber(column['width'])?.toDouble()) {
          final width? when width.isFinite && width > 0 => width,
          _ => null,
        },
        isEnd: column['align'] == 'end',
      ),
  ];

  List<Widget> _cells(int index, Object? item) {
    if (_built[index] case (item: final before, :final cells) when identical(before, item)) return cells;
    final cells = [
      for (var i = 0; i < b.node.children.length; i++) b.template({'item': item, 'index': index}, child: i),
    ];
    _built[index] = (item: item, cells: cells);
    return cells;
  }

  /// A list in state in the order asked for. Numbers go by size, and what is missing last.
  /// With each row goes its place in state, which a page needs to change it.
  List<(int, Object?)> _sorted(List items) {
    final all = [...items.indexed], sort = _sort;
    if (sort == null || sort.isEmpty) return all;
    final field = sort.replaceFirst('-', '').split('.'), down = sort.startsWith('-');
    int compare((int, Object?) one, (int, Object?) other) {
      final a = readPath(one.$2, field), b = readPath(other.$2, field);
      if (a == null || b == null) {
        return a == b
            ? one.$1 - other.$1
            : a == null
            ? 1
            : -1;
      }
      final x = asNumber(a), y = asNumber(b);
      final order = x != null && y != null
          ? x.compareTo(y)
          : asText(a).toLowerCase().compareTo(asText(b).toLowerCase());
      return order == 0
          ? one.$1 - other.$1
          : down
          ? -order
          : order;
    }

    return all..sort(compare);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final columns = _columns, header = b.slot('header'), rows = _rows;
      if (columns.isEmpty) return const SizedBox.shrink();
      final items = rows == null ? _sorted(asList(b.value('items'))) : [...rows.items.indexed];
      final available = room.maxWidth.isFinite ? room.maxWidth : MediaQuery.sizeOf(context).width;
      final widths = _fit(columns, available);
      final asCards = available < _narrow && b.string('narrow') != 'scroll' && _sum(widths) > available;
      final table = asCards
          ? _Cards(this, columns, items, rows == null ? null : header)
          : _Grid(this, columns, items, widths, available, rows == null ? null : header);
      if (rows == null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [?header, table],
        );
      }
      return Stack(
        children: [
          RefreshIndicator(
            onRefresh: rows.reload,
            // The rows scroll inside what scrolls sideways.
            notificationPredicate: (scroll) => scroll.metrics.axis == Axis.vertical,
            child: table,
          ),
          if (rows.isReloading && items.isNotEmpty)
            const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
        ],
      );
    },
  );

  /// The width of each column. Room that is left goes to those that did not ask for a
  /// width of their own.
  List<double> _fit(List<_Column> columns, double available) {
    final widths = [
      for (final (i, column) in columns.indexed)
        (column.width ?? (i == 0 ? _firstWidth : _width)) + (i == 0 && _selects ? _check : 0),
    ];
    final open = [
      for (final (i, column) in columns.indexed)
        if (column.width == null) i,
    ];
    final left = available - _sum(widths);
    if (left <= 0) {
      double spare(int i) => widths[i] - _least - (i == 0 && _selects ? _check : 0);
      final room = open.fold(0.0, (sum, i) => sum + spare(i));
      if (room > 0 && room >= -left) {
        for (final i in open) {
          widths[i] += left * spare(i) / room;
        }
        return widths;
      }
      // Something has to be seen of the others.
      if (columns.length > 1) widths[0] = min(widths[0], max(available * .6, 96));
      return widths;
    }
    final share = open.isEmpty ? [for (var i = 0; i < widths.length; i++) i] : open;
    for (final i in share) {
      widths[i] += left / share.length;
    }
    return widths;
  }

  static double _sum(List<double> widths) => widths.fold(0, (sum, width) => sum + width);

  int get _count => _rows?.items.length ?? 0;

  Widget _more(BuildContext context, int count) => TextButton(
    onPressed: () => setState(() => _shown += _step),
    child: Text('${b.host.word(UiWord.more)} (${count - _shown})'),
  );

  /// Below the last row, in the middle of what can be seen.
  Widget _end(BuildContext context) => endOfRows(context, b, _rows!);
}

Color _chosenOn(BuildContext context, Color surface) =>
    Color.alphaBlend(Theme.of(context).colorScheme.primary.withAlpha(31), surface);

/// The table as a table.
class _Grid extends StatelessWidget {
  const _Grid(this.table, this.columns, this.items, this.widths, this.available, this.header);

  final _DataGridState table;
  final List<_Column> columns;
  final List<(int, Object?)> items;
  final List<double> widths;
  final double available;

  /// Scrolls away with the rows, while the headings stay.
  final Widget? header;

  /// As high as its rows, in a page that scrolls. Otherwise it scrolls by itself.
  bool get isLow => table._rows == null;

  @override
  Widget build(BuildContext context) {
    final b = table.b, colors = Theme.of(context).colorScheme, total = _DataGridState._sum(widths);
    final chosen = table._selects ? table._chosen : const <String>{};
    final surface = colors.surface, line = colors.outlineVariant;

    Widget row(int i) {
      final (index, item) = items[i];
      final isChosen = chosen.contains(asText(table._idOf(item))), cells = table._cells(index, item);
      final made = GridRow(
        widths: widths,
        scroll: table._sideways,
        color: isChosen ? _chosenOn(context, surface) : surface,
        line: line,
        minHeight: _DataGridState._rowHeight,
        children: [
          for (final (i, cell) in cells.take(columns.length).indexed)
            _cell(
              columns[i],
              i == 0 && table._selects
                  ? Row(
                      children: [
                        Checkbox(value: isChosen, onChanged: (_) => table._choose(item)),
                        Expanded(child: cell),
                      ],
                    )
                  : cell,
              // The box has its own room around it.
              start: i == 0 && table._selects ? 0 : 16,
            ),
        ],
      );
      if (!b.has('tap')) return made;
      return Semantics(
        button: true,
        child: InkWell(onTap: () => b.runFor('tap', {'item': item, 'index': index}), child: made),
      );
    }

    final headings = GridRow(
      widths: widths,
      scroll: table._sideways,
      color: colors.surfaceContainerHigh,
      line: line,
      minHeight: 44,
      children: [
        for (final (i, column) in columns.indexed)
          i == 0 && table._selects
              ? Row(
                  children: [
                    _ChooseAll(table, [for (final (_, item) in items) item], chosen),
                    Expanded(child: _Heading(table, column, start: 0)),
                  ],
                )
              : _Heading(table, column),
      ],
    );

    /// As wide as what can be seen, and always in sight.
    Widget across(Widget child) => GridRow(
      widths: [available, max(0, total - available)],
      scroll: table._sideways,
      color: surface,
      line: surface,
      children: [child, const SizedBox.shrink()],
    );

    final nothing = SizedBox(
      width: available,
      child: b.slot('empty') ?? b.host.buildMessage(context, b.host.word(UiWord.nothing)),
    );
    final body = isLow
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              headings,
              if (items.isEmpty) nothing,
              for (var i = 0; i < min(items.length, table._shown); i++) row(i),
              if (items.length > table._shown) across(table._more(context, items.length)),
            ],
          )
        : CustomScrollView(
            controller: table._down,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (header != null)
                SliverToBoxAdapter(
                  child: across(Padding(padding: const EdgeInsets.all(16), child: header)),
                ),
              PinnedHeaderSliver(child: headings),
              SliverList.builder(
                itemCount: items.length + 1,
                itemBuilder: (context, i) {
                  if (i == items.length) return across(table._end(context));
                  table._rows!.needNear(i);
                  return row(i);
                },
              ),
            ],
          );

    return Scrollbar(
      controller: table._sideways,
      thumbVisibility: total > available + 1,
      child: SingleChildScrollView(
        controller: table._sideways,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: total,
          // For the splash of a tap.
          child: Material(type: MaterialType.transparency, child: body),
        ),
      ),
    );
  }

  static Widget _cell(_Column column, Widget child, {double start = 16}) => Padding(
    padding: EdgeInsetsDirectional.fromSTEB(start, 8, 16, 8),
    child: Align(
      alignment: column.isEnd ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: child,
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.table, this.column, {this.start = 16});
  final _DataGridState table;
  final _Column column;
  final double start;

  @override
  Widget build(BuildContext context) {
    final field = column.sort, sort = table._sort;
    final isUp = field != null && sort == field, isDown = field != null && sort == '-$field';
    final heading = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(start, 12, 16, 12),
      child: Row(
        mainAxisAlignment: column.isEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        spacing: 4,
        children: [
          Flexible(
            child: Text(
              column.label,
              style: Theme.of(context).textTheme.labelLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isUp || isDown) Icon(isUp ? Icons.arrow_upward : Icons.arrow_downward, size: 14),
        ],
      ),
    );
    if (field == null) return heading;
    return Semantics(
      button: true,
      child: InkWell(onTap: () => table._sortBy(field), child: heading),
    );
  }
}

class _ChooseAll extends StatelessWidget {
  const _ChooseAll(this.table, this.items, this.chosen);
  final _DataGridState table;
  final List items;
  final Set<String> chosen;

  @override
  Widget build(BuildContext context) {
    final here = items.where((item) => chosen.contains(asText(table._idOf(item)))).length;
    return Checkbox(
      tristate: true,
      value: here == 0
          ? false
          : here == items.length
          ? true
          : null,
      semanticLabel: table.b.host.word(UiWord.all),
      onChanged: items.isEmpty ? null : (_) => table._chooseAll(items),
    );
  }
}

/// The table on a narrow screen: a card for each row, with the first column as its title
/// and the others as a name and a value.
class _Cards extends StatelessWidget {
  const _Cards(this.table, this.columns, this.items, this.header);

  final _DataGridState table;
  final List<_Column> columns;
  final List<(int, Object?)> items;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final b = table.b, chosen = table._selects ? table._chosen : const <String>{};
    final tools = _tools(context, chosen);

    Widget card(int i) {
      final (index, item) = items[i];
      final cells = table._cells(index, item), isChosen = chosen.contains(asText(table._idOf(item)));
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          color: isChosen ? _chosenOn(context, Theme.of(context).colorScheme.surface) : null,
          child: InkWell(
            onTap: b.has('tap') ? () => b.runFor('tap', {'item': item, 'index': index}) : null,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(table._selects ? 4 : 16, 12, 16, 12),
              child: FittedRow(
                align: CrossAxisAlignment.start,
                children: [
                  if (table._selects) Checkbox(value: isChosen, onChanged: (_) => table._choose(item)),
                  Grow(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 6,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(minHeight: table._selects ? 48 : 0),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            heightFactor: 1,
                            child: cells.first,
                          ),
                        ),
                        for (final (i, column) in columns.indexed.skip(1))
                          FittedRow(
                            children: [
                              if (column.label.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 16),
                                  child: Text(column.label, style: b.theme.text(context, 'caption')),
                                ),
                              Grow(
                                child: Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  heightFactor: 1,
                                  child: cells[i],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (table._rows == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?tools,
          if (items.isEmpty) b.slot('empty') ?? b.host.buildMessage(context, b.host.word(UiWord.nothing)),
          for (var i = 0; i < min(items.length, table._shown); i++) card(i),
          if (items.length > table._shown) table._more(context, items.length),
        ],
      );
    }
    final above = [
      if (header != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: header),
      ?tools,
    ];
    return ListView.builder(
      controller: table._down,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: above.length + table._count + 1,
      itemBuilder: (context, i) {
        if (i < above.length) return above[i];
        final row = i - above.length;
        if (row == table._count) return table._end(context);
        table._rows!.needNear(row);
        return card(row);
      },
    );
  }

  /// What the headings do in a table.
  Widget? _tools(BuildContext context, Set<String> chosen) {
    final host = table.b.host, sort = table._sort;
    final sortable = [
      for (final column in columns)
        if (column.sort case final field?) (label: column.label, field: field),
    ];
    if (sortable.isEmpty && !table._selects) return null;
    final now = sortable.where((column) => sort == column.field || sort == '-${column.field}').firstOrNull;
    return FittedRow(
      children: [
        if (table._selects) _ChooseAll(table, [for (final (_, item) in items) item], chosen),
        const Grow(child: SizedBox.shrink()),
        if (sortable.isNotEmpty)
          PopupMenuButton<String>(
            onSelected: table._sortBy,
            itemBuilder: (_) => [
              for (final column in sortable) PopupMenuItem(value: column.field, child: Text(column.label)),
            ],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FittedRow(
                children: [
                  Icon(
                    now == null
                        ? Icons.sort
                        : sort!.startsWith('-')
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(now?.label ?? host.word(UiWord.sort), style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
