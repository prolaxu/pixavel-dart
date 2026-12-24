import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

void main() {
  test('a write into a row keeps the list a list', () {
    final state = UiState({
      'lines': [
        {'qty': 1},
        {'qty': 2},
      ],
    });
    state.write('lines.0.qty', 9);
    expect(state.read('lines'), [
      {'qty': 9},
      {'qty': 2},
    ]);
  });

  test('a write to a row that is gone changes nothing', () {
    final state = UiState({
      'lines': [
        {'qty': 1},
      ],
    });
    state.write('lines.5.qty', 9);
    state.write('lines.x.qty', 9);
    state.removeAt('lines', 7);
    state.removeAt('lines', -1);
    expect(state.read('lines'), [
      {'qty': 1},
    ]);
  });

  test('an empty list from the server becomes an object when it gets a name', () {
    final state = UiState({'form': <Object?>[]});
    state.write('form.name', 'Asha');
    expect(state.read('form'), {'name': 'Asha'});
  });

  test('a path through a plain value makes room for itself', () {
    final state = UiState({'a': 5});
    state.write('a.b.c', 1);
    expect(state.read('a.b.c'), 1);
  });

  test('what is stored is a copy', () {
    final state = UiState();
    final row = {'qty': 1};
    state.append('lines', row);
    state.append('lines', row);
    state.write('lines.0.qty', 9);
    expect(row, {'qty': 1});
    expect(state.read('lines.1.qty'), 1);
  });

  test('only readers above, at and below a write hear of it, once each', () {
    final state = UiState({
      'form': {'name': '', 'nameplate': ''},
    });
    final heard = <String>[];
    for (final path in ['form', 'form.name', 'form.name.first', 'form.nameplate', 'other']) {
      state.watch([path], () => heard.add(path));
    }
    void both() => heard.add('both');
    state.watch(['form', 'form.name'], both);

    state.write('form.name', 'A');
    expect(heard, unorderedEquals(['form', 'form.name', 'form.name.first', 'both']));

    heard.clear();
    state.write('form.name', 'A');
    expect(heard, isEmpty, reason: 'nothing changed');
  });

  test('a watcher may stop others while being told', () {
    final state = UiState({'a': 1});
    void second() {}
    state.watch(['a'], () => state.unwatch(['a'], second));
    state.watch(['a'], second);
    expect(() => state.write('a', 2), returnsNormally);
  });
}
