import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../app/host.dart';
import '../core/scope.dart';

/// The rows of a list or table, asked for page by page.
///
/// Rows stay while a new question is on its way, and an answer that arrives after the
/// question changed is dropped.
class RowSource extends ChangeNotifier {
  RowSource(this._page);

  static const _pause = Duration(milliseconds: 300);

  /// How close to the end a row is when the next page is asked for.
  static const _ahead = 5;

  final UiPageController _page;
  late String _path;
  Map<String, dynamic> _query = const {};
  int _perPage = 20;

  List<Object?> items = const [];

  /// Raised when [items] are other rows and not only more of them.
  int version = 0;

  /// Whether the newest [version] answers another question, so that the reader should
  /// start at the top. A refresh does not move them.
  bool isAnotherQuestion = false;

  /// What went wrong with the last page asked for.
  String? failure;

  bool _more = true;
  bool _isLoading = false;
  bool _isAsked = false;
  bool _isClosed = false;
  int _nextPage = 1;

  /// Raised by every reload, so that an answer knows whether it is still wanted.
  int _turn = 0;
  Timer? _waiting;

  bool get isReloading => _isLoading && _nextPage == 1;

  /// Nothing has come yet, and something will.
  bool get isStarting => items.isEmpty && (_isLoading || _waiting?.isActive == true);

  /// Rows are to follow after the last one.
  bool get hasMore => _more && !isReloading;

  /// Says what to ask. The first time it is asked at once, and then after a short pause,
  /// as a question often changes with every key.
  void ask(String path, Map<String, dynamic> query, int perPage) {
    if (_isAsked && path == _path && perPage == _perPage && jsonEncode(query) == jsonEncode(_query)) return;
    _path = path;
    _query = query;
    _perPage = perPage;
    if (!_isAsked) {
      _isAsked = true;
      unawaited(reload());
      return;
    }
    // What is on its way answers the old question.
    _turn++;
    _isLoading = false;
    isAnotherQuestion = true;
    _waiting?.cancel();
    _waiting = Timer(_pause, reload);
  }

  Future<void> reload() {
    _waiting?.cancel();
    _turn++;
    _nextPage = 1;
    _isLoading = false;
    return load();
  }

  /// Asks for the next page.
  Future<void> load() async {
    if (_isLoading || _isClosed) return;
    final turn = _turn, page = _nextPage;
    _isLoading = true;
    failure = null;
    notifyListeners();

    final response = await _send(page);
    if (_isClosed || turn != _turn) return;
    _isLoading = false;
    if (response.ok) {
      _add(_page.host.readRows(response.body, page, _perPage), page);
      if (page == 1) isAnotherQuestion = false;
    } else {
      failure = _page.host.failureText(response);
      notifyListeners();
    }
  }

  /// Asks again for every page that is there and then changes them all at once, so that a
  /// refresh does not throw anybody back to the top.
  Future<void> refresh({required bool quietly}) async {
    if (items.isEmpty || isReloading) return reload();
    _waiting?.cancel();
    final turn = ++_turn, host = _page.host;
    _isLoading = false;
    final pages = <UiRows>[];
    for (var page = 1; page < _nextPage; page++) {
      final response = await _send(page);
      if (_isClosed || turn != _turn) return;
      if (!response.ok) {
        // The page's own context, and the page is open.
        // ignore: use_build_context_synchronously
        if (!quietly && _page.isOpen) host.toast(_page.context, host.failureText(response), 'danger');
        return;
      }
      pages.add(host.readRows(response.body, page, _perPage));
      if (!pages.last.more) break;
    }
    failure = null;
    for (final (i, rows) in pages.indexed) {
      _add(rows, i + 1);
    }
  }

  /// Row [index] is about to be seen.
  void needNear(int index) {
    if (index < items.length - _ahead || !_more || _isLoading || failure != null || _waiting?.isActive == true) return;
    // This is called while drawing, when nothing may change.
    scheduleMicrotask(() {
      if (_more && failure == null) unawaited(load());
    });
  }

  Future<UiResponse> _send(int page) =>
      _page.host.send('GET', _path, query: {..._query, ..._page.host.pageQuery(page, _perPage)});

  void _add(UiRows rows, int page) {
    final before = page == 1 ? const <Object?>[] : items;
    // A row added on the server meanwhile pushes one we already have on to this page.
    final known = {
      for (final item in before)
        if (item case {'id': final Object id}) id,
    };
    final fresh = [
      for (final item in rows.items)
        if (item is! Map || !known.contains(item['id'])) item,
    ];
    items = [...before, ...fresh];
    if (page == 1) version++;
    // An API that ignores the page number would give the same rows for ever.
    _more = rows.more && fresh.isNotEmpty;
    _nextPage = page + 1;
    notifyListeners();
  }

  @override
  void dispose() {
    _isClosed = true;
    _waiting?.cancel();
    super.dispose();
  }
}
