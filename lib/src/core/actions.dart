import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/host.dart';
import 'builtin_actions.dart';
import 'definition.dart';
import 'expr.dart';
import 'form.dart';
import 'json.dart';
import 'scope.dart';

/// One compiled step: a request, a toast, a write to state.
class UiAction {
  UiAction._(Map json)
    : type = asText(json['do']),
      args = {
        for (final e in json.entries)
          if (!_structure.contains(e.key)) '${e.key}': Expr.compile(e.value),
      },
      condition = json['if'] == null ? null : Expr.compile(json['if']),
      node = UiNode.maybe(json['node']),
      then = list(json['then']),
      onError = list(json['catch']);

  static const _structure = {'do', 'if', 'node', 'then', 'catch'};

  static List<UiAction> list(Object? json) => [for (final action in asMaps(json)) UiAction._(action)];

  final String type;
  final Map<String, Expr> args;
  final Expr? condition;

  /// What a sheet or dialog shows.
  final UiNode? node;
  final List<UiAction> then;
  final List<UiAction> onError;
}

/// Ends the steps without a word, as a "no" to a question does.
class UiStop implements Exception {
  const UiStop();
}

/// The server said no. Goes to the step's `catch`, or to the person.
class UiFailed implements Exception {
  const UiFailed(this.response);
  final UiResponse response;
}

/// What a step gets: its arguments, worked out for this moment, and the page around it.
class UiCall {
  UiCall(this.action, this.scope);

  final UiAction action;
  final UiScope scope;

  UiPageController get page => scope.page;
  PixavelHost get host => page.host;

  /// The page's own, and only good while [isOpen].
  BuildContext get context => page.context;
  bool get isOpen => page.isOpen;

  Object? value(String name) => action.args[name]?.eval(scope);

  String text(String name) => asText(value(name));

  String? string(String name) => switch (value(name)) {
    null => null,
    final value => asText(value),
  };

  bool flag(String name) => truthy(value(name));

  Map<String, dynamic> map(String name) => {for (final e in asMap(value(name)).entries) '${e.key}': e.value};

  /// State, with paths that begin with `state.` or `shared.`.
  Object? read(String path) => page.read(path);
  void write(String path, Object? value) => page.write(path, value);

  /// What this package does for this step, for a handler that only adds to it.
  Future<Object?> builtIn() async => builtInActions[action.type]?.call(this);
}

/// Runs the steps in order. A failure, a form with a mistake or a "no" ends the list, and
/// so does the page being closed, so that a slow answer never acts on whatever is open by
/// then. True when it got to the end.
///
/// A failure nobody handles is shown as a toast, or given to [onFailure].
Future<bool> runActions(List<UiAction> actions, UiScope scope, {void Function(UiResponse)? onFailure}) async {
  for (final action in actions) {
    if (!scope.page.isOpen) return false;
    if (action.condition case final condition? when !truthy(condition.eval(scope))) continue;
    if (!await _run(action, scope, onFailure)) return false;
  }
  return true;
}

/// Steps that wait for the person. Closing them without an answer is no answer, and what
/// `into` held before stays.
const _asking = {'sheet', 'dialog', 'navigate', 'native'};

Future<bool> _run(UiAction action, UiScope scope, void Function(UiResponse)? onFailure) async {
  final call = UiCall(action, scope), page = scope.page, form = page.forms.last;
  final handler = page.registry.actions[action.type];
  if (handler == null) {
    debugPrint('Pixavel: this app does not know the action "${action.type}".');
    return true;
  }
  final submits = call.flag('validate');
  if (submits && (!await form.check() || !page.isOpen)) return false;

  final isRequest = action.type == 'request', isRead = isRequest && (call.string('method') ?? 'GET') == 'GET';
  final loading = call.string('loading'), into = call.string('into');
  // Saving twice is a mistake. Reading again is not: the question has changed.
  if (loading != null && !isRead && truthy(page.read(loading))) return false;
  final isLatest = isRead ? page.takeTurn(into ?? loading ?? '') : () => true;
  final below = page.forms.length > 1 ? page.forms[page.forms.length - 2] : null;

  final Object? result;
  try {
    // The handler reads its arguments before anything can change them, and only then is
    // `loading` written.
    final running = Future.sync(() => handler(call));
    if (loading != null) page.write(loading, true);
    result = await running;
  } on UiStop {
    return false;
  } on UiFailed catch (failure) {
    if (isLatest() || into == null) await _failed(failure.response, action, scope, form, onFailure);
    return false;
  } catch (error, stack) {
    reportError(error, stack);
    await _failed(const UiResponse(500), action, scope, form, onFailure);
    return false;
  } finally {
    if (loading != null && isLatest()) page.write(loading, false);
  }
  if (into != null && !isLatest()) return false;

  if (submits && isRequest) {
    form.saved();
    if (page.mistakes.isNotEmpty) page.write('state.errors', const <String, dynamic>{});
  } else if (submits && below != null) {
    // A popup handed its values to the page, which has them to save now.
    form.saved();
    below.touch(call.string('path') ?? into ?? 'state');
  }

  // The page may be closed by now. `shared` outlives it and still gets its answer; no
  // other step runs, as runActions sees to.
  if (into != null && (result != null || !_asking.contains(action.type))) {
    final from = call.string('from');
    page.write(into, from == null ? result : readFrom(result, from));
    if (_asking.contains(action.type)) {
      form.touch(into);
      page.forgetMistake(into);
    }
  }
  return runActions(action.then, result == null ? scope : scope.child({'event': result}), onFailure: onFailure);
}

Future<void> _failed(
  UiResponse response,
  UiAction action,
  UiScope scope,
  UiForm form,
  void Function(UiResponse)? onFailure,
) async {
  final page = scope.page;
  // Laravel's 422, for the fields it is about.
  if (response.body case {'errors': final Map errors} when errors.isNotEmpty) {
    page.write('state.errors', errors);
    if (page.isOpen) unawaited(form.showMistake());
  }

  if (action.onError.isNotEmpty) {
    await runActions(action.onError, scope.child({'event': response.body}));
  } else if (onFailure != null) {
    onFailure(response);
  } else if (page.isOpen) {
    page.host.toast(page.context, page.host.failureText(response), 'danger');
  }
}
