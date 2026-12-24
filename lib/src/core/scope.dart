import 'package:flutter/widgets.dart';

import '../app/host.dart';
import '../app/plugin.dart';
import 'form.dart';
import 'state.dart';

/// What belongs to one open page: its state, its forms and its lists.
class UiPageController {
  UiPageController({
    required this.host,
    required this.registry,
    required this.state,
    required this.shared,
    required State owner,
    this.confirmLeave = false,
  }) : _owner = owner;

  final PixavelHost host;
  final UiRegistry registry;
  final UiState state;

  /// State of the whole app, the same for every page.
  final UiState shared;
  final State _owner;

  /// The page's form, and those of the popups open over it. The last one is on top.
  late final List<UiForm> forms = [UiForm(confirmLeave: confirmLeave)];
  final bool confirmLeave;

  /// How each list on the page loads its rows again, by id. Quietly means that a failure
  /// is not worth mentioning, as nobody asked.
  final Map<String, Future<void> Function({required bool quietly})> lists = {};

  bool closed = false;

  bool get isOpen => !closed && _owner.mounted;

  /// The page's own context. An action that waits for the server must not depend on the
  /// button that started it: that may be gone by then.
  BuildContext get context => _owner.context;

  Future<void> refresh({String? id, bool quietly = false}) => Future.wait([
    for (final entry in lists.entries.toList())
      if (id == null || entry.key == id) entry.value(quietly: quietly),
  ]);

  /// Paths here begin with `state.` or `shared.`.
  Object? read(String path) => _at(path, (state, rest) => state.read(rest));
  void write(String path, Object? value) => _at(path, (state, rest) => state.write(rest, value));
  void append(String path, Object? value) => _at(path, (state, rest) => state.append(rest, value));

  /// Takes out one entry. What the server said about the ones after it moves along.
  void removeAt(String path, int index) {
    _at(path, (state, rest) => state.removeAt(rest, index));
    _moveMistakes(
      path,
      (i) => i == index
          ? null
          : i > index
          ? i - 1
          : i,
    );
  }

  /// Puts one entry [by] places further, or not at all when there is no such place.
  void move(String path, int index, int by) {
    final to = index + by;
    if (!_at(path, (state, rest) => state.move(rest, index, to))) return;
    _moveMistakes(
      path,
      (i) => i == index
          ? to
          : i > index && i <= to
          ? i - 1
          : i < index && i >= to
          ? i + 1
          : i,
    );
  }

  /// What the server said about the fields, from a 422.
  Map get mistakes => switch (state.read('errors')) {
    final Map errors => errors,
    _ => const {},
  };

  /// The server names a field its own way: `state.form.ship.city` may be `form.ship.city`,
  /// `ship.city` or `city` there. The longest name that fits is the one.
  String? mistakeKey(String path) {
    final errors = mistakes;
    if (errors.isEmpty) return null;
    for (final name in _names(path)) {
      if (errors.containsKey(name)) return name;
    }
    return null;
  }

  /// The person changed what is at [path], so what the server said about it is over.
  void forgetMistake(String path) {
    if (mistakeKey(path) case final key?) state.write('errors', {...mistakes}..remove(key));
  }

  void _moveMistakes(String path, int? Function(int index) to) {
    if (mistakes.isEmpty) return;
    final starts = [for (final name in _names(path)) '$name.'];
    final moved = <String, dynamic>{};
    for (final MapEntry(:key, :value) in mistakes.entries) {
      final start = starts.where('$key'.startsWith).firstOrNull;
      final rest = start == null ? const <String>[] : '$key'.substring(start.length).split('.');
      final index = rest.isEmpty ? null : int.tryParse(rest.first);
      if (index == null) {
        moved['$key'] = value;
      } else if (to(index) case final place?) {
        moved['$start${[place, ...rest.skip(1)].join('.')}'] = value;
      }
    }
    state.write('errors', moved);
  }

  static Iterable<String> _names(String path) sync* {
    final parts = path.split('.');
    for (var i = 1; i < parts.length; i++) {
      yield parts.sublist(i).join('.');
    }
  }

  final Map<String, int> _turns = {};

  /// Two requests for the same place may answer in any order. Only the last one asked
  /// counts: `final isLatest = page.takeTurn(path)`.
  bool Function() takeTurn(String path) {
    final turn = _turns[path] = (_turns[path] ?? 0) + 1;
    return () => _turns[path] == turn;
  }

  void watch(Iterable<String> paths, Watcher watcher) {
    for (final path in paths) {
      _at(path, (state, rest) => state.watch([rest], watcher));
    }
  }

  void unwatch(Iterable<String> paths, Watcher watcher) {
    for (final path in paths) {
      _at(path, (state, rest) => state.unwatch([rest], watcher));
    }
  }

  T _at<T>(String path, T Function(UiState state, String rest) use) {
    final dot = path.indexOf('.');
    return use(path.startsWith('shared.') ? shared : state, path.substring(dot + 1));
  }
}

/// The names an expression can see: `state`, `shared`, `params`, and in places also
/// `item`, `index` and `event`.
class UiScope {
  const UiScope(this.page, this.locals);

  final UiPageController page;
  final Map<String, Object?> locals;

  UiScope child(Map<String, Object?> more) => UiScope(page, {...locals, ...more});

  Object? read(List<String> path) => switch (path.first) {
    'state' => page.state.read(path.skip(1).join('.')),
    'shared' => page.shared.read(path.skip(1).join('.')),
    final name => readPath(locals[name], path.skip(1)),
  };
}
