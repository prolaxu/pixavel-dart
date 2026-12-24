typedef Watcher = void Function();

/// State where every reader hears only about the paths it reads.
///
/// Typing in one field of a form must not rebuild the other nine, so there is no single
/// "something changed": a write to `form.name` reaches the readers of `form.name`, of
/// `form` above it and of anything below it, and nobody else.
///
/// What is stored is never changed in place. A write makes new containers along its path
/// and keeps all others, so whoever holds a row can tell with `identical` whether it is
/// still the same. Treat what [read] gives as read-only.
class UiState {
  UiState([Object? initial]) : _data = initial is Map ? _named(initial) : const <String, dynamic>{};

  Object? _data;
  final _Listeners _listeners = _Listeners();

  /// Called after every write with the path that was written.
  void Function(String path)? onWrite;

  /// Reads `form.name` or `lines.0.qty`; null when any part of the way is missing.
  Object? read(String path) => readPath(_data, path.split('.'));

  /// A position that a list does not have is ignored: the row was removed meanwhile.
  void write(String path, Object? value) {
    final keys = path.split('.'), before = readPath(_data, keys);
    if (identical(value, before) || (value != null && value is! Map && value is! List && value == before)) return;
    final after = _with(_data, keys, 0, value);
    if (identical(after, _data)) return;
    _data = after;
    for (final watcher in _listeners.of(keys)) {
      watcher();
    }
    onWrite?.call(path);
  }

  void append(String path, Object? value) => write(path, [..._list(path), value]);

  void removeAt(String path, int index) {
    final list = _list(path);
    if (index >= 0 && index < list.length) write(path, [...list]..removeAt(index));
  }

  /// False when one of the two places does not exist.
  bool move(String path, int from, int to) {
    final list = _list(path);
    if (from == to || from < 0 || to < 0 || from >= list.length || to >= list.length) return false;
    final moved = [...list], entry = moved.removeAt(from);
    write(path, moved..insert(to, entry));
    return true;
  }

  void watch(Iterable<String> paths, Watcher watcher) {
    for (final path in paths) {
      _listeners.add(path.split('.'), 0, watcher);
    }
  }

  void unwatch(Iterable<String> paths, Watcher watcher) {
    for (final path in paths) {
      _listeners.remove(path.split('.'), 0, watcher);
    }
  }

  List _list(String path) => switch (read(path)) {
    final List list => list,
    _ => const [],
  };

  /// [at] with [value] at the end of [keys], or [at] itself when there is no such place.
  static Object? _with(Object? at, List<String> keys, int depth, Object? value) {
    if (depth == keys.length) return value;
    final key = keys[depth], position = int.tryParse(key);

    // Many servers cannot tell an empty object from an empty list, so [] becomes an
    // object when it gets a name.
    if (at is List && (at.isNotEmpty || position != null)) {
      if (position == null || position < 0 || position >= at.length) return at;
      final before = at[position], after = _with(before, keys, depth + 1, value);
      return identical(before, after) ? at : ([...at]..[position] = after);
    }
    final map = at is Map ? at : const {};
    final before = map[key], after = _with(before, keys, depth + 1, value);
    return identical(before, after) && map.containsKey(key) ? at : (_named(map)..[key] = after);
  }

  static Map<String, dynamic> _named(Map map) =>
      map is Map<String, dynamic> ? {...map} : {for (final e in map.entries) '${e.key}': e.value};
}

/// Who listens to a path, kept as a tree: a write looks only along its own path and
/// below it, however many others there are.
class _Listeners {
  final Set<Watcher> _here = {};
  final Map<String, _Listeners> _below = {};

  void add(List<String> keys, int depth, Watcher watcher) =>
      depth == keys.length ? _here.add(watcher) : (_below[keys[depth]] ??= _Listeners()).add(keys, depth + 1, watcher);

  void remove(List<String> keys, int depth, Watcher watcher) {
    if (depth == keys.length) {
      _here.remove(watcher);
      return;
    }
    final next = _below[keys[depth]];
    next?.remove(keys, depth + 1, watcher);
    if (next != null && next._here.isEmpty && next._below.isEmpty) _below.remove(keys[depth]);
  }

  /// Gathered before anyone is told: a watcher may start or stop others.
  Set<Watcher> of(List<String> keys) {
    final found = <Watcher>{};
    _Listeners? at = this;
    for (final key in keys) {
      found.addAll(at!._here);
      at = at._below[key];
      if (at == null) return found;
    }
    at!._collect(found);
    return found;
  }

  void _collect(Set<Watcher> into) {
    into.addAll(_here);
    for (final next in _below.values) {
      next._collect(into);
    }
  }
}

/// Walks maps by name and lists by position.
Object? readPath(Object? from, Iterable<String> keys) {
  var at = from;
  for (final key in keys) {
    if (at is Map) {
      at = at[key];
    } else if (at is List) {
      final i = int.tryParse(key);
      at = i != null && i >= 0 && i < at.length ? at[i] : null;
    } else {
      return null;
    }
  }
  return at;
}
