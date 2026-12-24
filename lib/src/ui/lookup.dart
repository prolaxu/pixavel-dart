import 'dart:async';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/json.dart';
import 'control.dart';
import 'fields.dart';
import 'node_view.dart';

/// Chooses from records that the server searches. State holds the whole record, or a list
/// of them, so the page can show and send any part of it.
Widget lookupInput(UiBuild b) {
  final chosen = _records(b.model);
  return UiControl(
    b,
    builder: (decoration, changed) => PickerBox(
      decoration: decoration,
      icon: Icons.search,
      text: [for (final record in chosen) asText(asMap(record)[b.text('title')])].join(', '),
      onClear: clearer(b, changed),
      onTap: () => showModalBottomSheet<void>(
        context: b.context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _LookupSheet(b, changed),
      ),
    ),
  );
}

List _records(Object? model) => model is List ? model : [if (truthy(model)) model];

class _LookupSheet extends StatefulWidget {
  const _LookupSheet(this.b, this.changed);
  final UiBuild b;
  final ValueChanged<Object?> changed;

  @override
  State<_LookupSheet> createState() => _LookupSheetState();
}

class _LookupSheetState extends State<_LookupSheet> {
  static const _pause = Duration(milliseconds: 300), _perPage = 20;

  late List _chosen = _records(widget.b.model);
  List _found = const [];
  String _search = '';
  int _page = 0;
  bool _more = true;
  bool _isLoading = false;
  String? _failure;

  /// Raised by every new search: an answer to an older one is dropped.
  int _turn = 0;
  Timer? _waiting;
  final _scroll = ScrollController();

  UiBuild get b => widget.b;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _waiting?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _type(String text) {
    _search = text;
    _turn++;
    _waiting?.cancel();
    _waiting = Timer(_pause, () {
      _page = 0;
      _isLoading = false;
      unawaited(_load());
    });
  }

  Future<void> _load() async {
    if (_isLoading) return;
    final turn = _turn, page = _page + 1, host = b.host;
    setState(() {
      _isLoading = true;
      _failure = null;
    });
    final response = await host.send(
      'GET',
      asUrl(b.node.props['url']!, b.scope),
      query: {...asMap(b.value('query')).cast(), 'search': _search, ...host.pageQuery(page, _perPage)},
    );
    if (!mounted || turn != _turn) return;
    setState(() {
      _isLoading = false;
      if (!response.ok) {
        _failure = host.failureText(response);
        return;
      }
      final rows = host.readRows(response.body, page, _perPage);
      _found = page == 1 ? rows.items : [..._found, ...rows.items];
      _page = page;
      _more = rows.more;
    });
    if (page == 1 && _scroll.hasClients) _scroll.jumpTo(0);
  }

  Object? _id(Object? record) => asMap(record)[b.string('key') ?? 'id'];

  void _tap(Object? record) {
    if (!b.flag('multiple')) {
      widget.changed(record);
      Navigator.pop(context);
      return;
    }
    final id = asText(_id(record));
    final others = [
      for (final other in _chosen)
        if (asText(_id(other)) != id) other,
    ];
    setState(() => _chosen = others.length < _chosen.length ? others : [...others, record]);
    widget.changed(_chosen);
  }

  Widget _row(int i) {
    if (i == _found.length) {
      // The end is in sight, so ask for more once this is drawn.
      if (_failure == null && !_isLoading) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      return _failure == null
          ? b.host.buildLoading(context)
          : b.host.buildMessage(context, _failure!, onRetry: () => unawaited(_load()));
    }
    final record = _found[i], subtitle = asText(asMap(record)[b.text('subtitle')]);
    return ListTile(
      title: Text(asText(asMap(record)[b.text('title')])),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: _chosen.any((other) => asText(_id(other)) == asText(_id(record))) ? const Icon(Icons.check) : null,
      onTap: () => _tap(record),
    );
  }

  @override
  Widget build(BuildContext context) {
    final host = b.host, isEmpty = _found.isEmpty && !_isLoading && _failure == null && !_more;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                onChanged: _type,
                decoration: InputDecoration(hintText: host.word(UiWord.search), prefixIcon: const Icon(Icons.search)),
              ),
            ),
            Expanded(
              child: isEmpty
                  ? host.buildMessage(context, host.word(UiWord.nothing))
                  : ListView.builder(
                      controller: _scroll,
                      itemCount: _found.length + (_more || _failure != null ? 1 : 0),
                      itemBuilder: (_, i) => _row(i),
                    ),
            ),
            if (b.flag('multiple'))
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(host.word(UiWord.done))),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
