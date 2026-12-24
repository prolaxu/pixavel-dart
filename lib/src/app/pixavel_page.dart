import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/actions.dart';
import '../core/definition.dart';
import '../core/expr.dart';
import '../core/json.dart';
import '../core/scope.dart';
import '../core/state.dart';
import '../ui/form_scope.dart';
import '../ui/node_view.dart';
import 'client.dart';
import 'host.dart';
import 'page_frame.dart';

/// A whole page: title bar, body and footer.
class PixavelPage extends _PageWidget {
  const PixavelPage(super.name, {super.params, super.key}) : super(bare: false);
}

/// Only a page's body, for part of a screen the app draws itself. A page with a list
/// needs a height from its parent, as any scrolling widget does.
class PixavelView extends _PageWidget {
  const PixavelView(super.name, {super.params, super.key}) : super(bare: true);
}

abstract class _PageWidget extends StatefulWidget {
  const _PageWidget(this.name, {required this.bare, this.params = const {}, super.key});

  final String name;

  /// Read in the page as `{{params.id}}`.
  final Map<String, dynamic> params;
  final bool bare;

  @override
  State<_PageWidget> createState() => _PageState();
}

class _PageState extends State<_PageWidget> {
  static const _syncEvery = Duration(minutes: 5);

  PixavelClient? _client;
  UiDefinition? _page;
  UiScope? _scope;

  /// Why the page itself could not be had.
  Object? _failure;

  /// Why what it shows could not be loaded, as long as it never was.
  UiResponse? _loadFailure;
  bool _loadedOnce = false;
  Timer? _polling;
  final List<StreamSubscription<void>> _topics = [];

  /// Set while something has changed that is not on screen yet.
  Timer? _catchingUp;

  /// Remembers how far the page was scrolled, over a new version of it.
  var _places = PageStorageBucket();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final client = Pixavel.of(context);
    if (client == _client) return;
    _client?.unwatchDesign(_redesign);
    _client = client..watchDesign(_redesign);
    _start();
    client.sync(olderThan: _syncEvery);
  }

  @override
  void didUpdateWidget(_PageWidget old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name || !mapEquals(old.params, widget.params)) _start();
  }

  @override
  void dispose() {
    _close();
    _client?.unwatchDesign(_redesign);
    super.dispose();
  }

  void _start() {
    _close();
    _places = PageStorageBucket();
    _page = _scope = _failure = null;
    if (_client!.ready(widget.name) case final page?) {
      _open(page);
    } else {
      unawaited(_fetch());
    }
  }

  void _close() {
    _polling?.cancel();
    _catchingUp?.cancel();
    _catchingUp = null;
    for (final topic in _topics) {
      unawaited(topic.cancel());
    }
    _topics.clear();
    _scope?.page.closed = true;
  }

  /// The server has a new version of the pages, maybe of this one.
  Future<void> _redesign() async {
    final client = _client!, name = widget.name, before = _page;
    if (before != null && identical(client.ready(name), before)) return;
    final forms = _scope?.page.forms;
    if (!client.isPreview && forms != null && (forms.length > 1 || forms.first.isDirty)) return;
    try {
      final page = await client.load(name);
      if (!mounted || client != _client || name != widget.name || !identical(before, _page)) return;
      setState(() {
        final kept = before == null ? null : _changed(before);
        _close();
        _failure = null;
        _open(page, kept: kept);
      });
    } catch (error, stack) {
      if (error is! PageFailure && error is! UiTooNew) reportError(error, stack);
      // Whoever writes the page wants to see that it is broken; others keep the one they have.
      if (client.isPreview && mounted && name == widget.name) {
        setState(() {
          _close();
          _page = _scope = null;
          _failure = error;
        });
      }
    }
  }

  /// The state that is no longer what [page] began with.
  Map<String, Object?> _changed(UiDefinition page) => {
    for (final MapEntry(:key, :value) in asMap(page.state).entries)
      if (_scope!.page.state.read('$key') case final now when !identical(now, value) && now != value) '$key': now,
  };

  /// Soon, once for many changes at a time, and as soon as somebody looks at the page.
  void _catchUp() => _catchingUp ??= Timer(const Duration(milliseconds: 300), () {
    _catchingUp = null;
    if (_poll()) return;
    _catchingUp = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_poll()) return;
      timer.cancel();
      _catchingUp = null;
    });
  });

  /// Loads everything again without a word, but only for a page somebody is looking at.
  /// False when it is not the moment.
  bool _poll() {
    final app = WidgetsBinding.instance.lifecycleState;
    final isSeen =
        (app == null || app == AppLifecycleState.resumed) &&
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        // The newer name for this is not in the oldest Flutter we support.
        // ignore: deprecated_member_use
        TickerMode.getNotifier(context).value;
    if (!isSeen || !_loadedOnce && _page!.onLoad.isNotEmpty) return false;
    // Nobody wants what they are typing replaced by what it was.
    final form = _scope!.page.forms.first;
    if (_page!.onLoad.any((action) => form.isEdited(asText(action.args['into']?.eval(_scope!))))) return false;
    unawaited(_load(quietly: true));
    unawaited(_scope!.page.refresh(quietly: true));
    return true;
  }

  Future<void> _fetch() async {
    final client = _client!, name = widget.name;
    bool isWanted() => mounted && client == _client && name == widget.name && _page == null;
    try {
      final page = await client.load(name);
      if (isWanted()) setState(() => _open(page));
    } catch (error, stack) {
      // The first two are ordinary; anything else is a page this app cannot read.
      if (error is! PageFailure && error is! UiTooNew) reportError(error, stack);
      if (isWanted()) setState(() => _failure = error);
    }
  }

  void _open(UiDefinition page, {Map<String, Object?>? kept}) {
    final controller = UiPageController(
      host: _client!.host,
      registry: _client!.registry,
      shared: _client!.shared,
      state: UiState(
        kept == null
            ? page.state
            : {for (final MapEntry(:key, :value) in asMap(page.state).entries) '$key': kept['$key'] ?? value},
      ),
      owner: this,
      confirmLeave: page.confirmLeave,
    );
    _page = page;
    _scope = UiScope(controller, {'params': widget.params});
    _loadFailure = null;
    _loadedOnce = false;
    _polling = page.every == null ? null : Timer.periodic(page.every!, (_) => _poll());
    for (final topic in {for (final topic in page.listen) asText(topic.eval(_scope!))}) {
      if (topic.isEmpty) continue;
      _topics.add(_client!.host.listen(topic, _client!.live).listen((_) => _catchUp(), onError: reportError));
    }
    if (page.onLoad.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// Runs the page's `onLoad`, all steps side by side. A failure takes the page's place
  /// only while there is nothing to show; later it is a toast over what is there.
  Future<void> _load({bool quietly = false}) async {
    final scope = _scope;
    if (!mounted || scope == null) return;
    UiResponse? failure;
    await Future.wait([
      for (final action in _page!.onLoad) runActions([action], scope, onFailure: (response) => failure ??= response),
    ]);
    if (!mounted || scope != _scope) return;

    if (failure != null && _loadedOnce) {
      if (!quietly) _client!.host.toast(context, _client!.host.failureText(failure!), 'danger');
    } else if (_loadFailure != failure) {
      setState(() => _loadFailure = failure);
    }
    _loadedOnce = _loadedOnce || failure == null;
  }

  @override
  Widget build(BuildContext context) {
    final page = _page, scope = _scope, host = _client!.host;
    if (page == null || scope == null) {
      final waiting = _failure == null ? host.buildLoading(context) : _notOpened(host, _failure!);
      if (widget.bare) return waiting;
      return host.buildPage(
        context,
        UiPageParts(name: widget.name, title: const SizedBox.shrink(), body: waiting, scrolls: true),
      );
    }

    final body = _loadFailure == null
        ? NodeView(page.body, scope)
        : host.buildMessage(context, host.failureText(_loadFailure!), onRetry: _loadAgain);
    // A new scope is a new page: nothing of the old one may live on in it.
    return FormScope(
      form: scope.page.forms.first,
      host: host,
      child: PageStorage(
        bucket: _places,
        child: KeyedSubtree(
          key: ObjectKey(scope),
          child: widget.bare
              ? body
              : host.buildPage(
                  context,
                  UiPageParts(
                    name: widget.name,
                    title: _Title(page.title, scope),
                    body: body,
                    scrolls: page.body.fills || _loadFailure != null,
                    actions: [for (final action in page.actions) NodeView(action, scope)],
                    footer: page.footer == null ? null : NodeView(page.footer!, scope),
                    onRefresh: page.onLoad.isEmpty ? null : _load,
                    options: page.options,
                  ),
                ),
        ),
      ),
    );
  }

  void _loadAgain() {
    setState(() => _loadFailure = null);
    unawaited(_load());
  }

  Widget _notOpened(PixavelHost host, Object failure) => switch (failure) {
    UiTooNew() => host.buildMessage(context, host.word(UiWord.updateApp)),
    PageFailure(status: 403 || 404) => host.buildMessage(context, host.word(UiWord.unavailable)),
    _ => host.buildMessage(
      context,
      host.word(failure is PageFailure && failure.status == 0 ? UiWord.offline : UiWord.failed),
      onRetry: () => setState(_start),
    ),
  };
}

class _Title extends StatefulWidget {
  const _Title(this.title, this.scope);
  final Expr title;
  final UiScope scope;

  @override
  State<_Title> createState() => _TitleState();
}

class _TitleState extends State<_Title> {
  late final _watched = widget.title.watches.toList();

  @override
  void initState() {
    super.initState();
    widget.scope.page.watch(_watched, _redraw);
  }

  @override
  void dispose() {
    widget.scope.page.unwatch(_watched, _redraw);
    super.dispose();
  }

  void _redraw() => setState(() {});

  @override
  Widget build(BuildContext context) => Text(asText(widget.title.eval(widget.scope)));
}
