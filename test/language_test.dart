import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

class Nepali extends TestHost {
  Nepali(super.pages, {super.manifest, this.language});

  @override
  String? language;
  final List<Object?> asked = [];

  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) {
    asked.add(query?['lang']);
    return super.request(method, path, query: query, body: body);
  }
}

void main() {
  test('spec/words.json has everything the app says by itself', () {
    final host = Nepali({});
    final said = {
      for (final word in UiWord.values) host.word(word),
      for (final rule in const ['required', 'accepted', 'email', 'number', 'url', 'same', 'digits', 'other'])
        host.mistake(rule, null),
      host.mistake('digits', ':n'),
      for (final rule in const ['min', 'max']) ...[
        host.mistake(rule, ':n'),
        host.mistake(rule, ':n', isAmount: true),
        host.mistake(rule, ':n', isList: true),
      ],
      for (final rule in const ['after', 'before']) host.mistake(rule, '2027-01-01').replaceAll('1 Jan 2027', ':n'),
    };
    expect(said, {...spec('words.json') as List});
  });

  testWidgets('the server gives the app its words, and pages are kept for each language', (tester) async {
    final cache = MemoryCache();
    final form = page(
      column([
        node(
          'field',
          model: 'state.name',
          props: {
            'label': 'नाम',
            'rules': ['required', 'min:3'],
          },
        ),
        button('पठाउनुहोस्', [
          {'do': 'set', 'path': 'state.ok', 'value': 1, 'validate': true},
        ]),
      ]),
      state: {'name': '', 'ok': 0},
    );
    final host = Nepali(
      {'p': form},
      language: 'ne',
      manifest: {
        'words': {'This is required.': 'यो आवश्यक छ।', 'At least :n characters.': 'कम्तीमा :n अक्षर।', 'Next': ''},
      },
    );
    await open(tester, host, client: PixavelClient(host, cache: cache));
    expect(host.asked, everyElement('ne'));
    await tap(tester, 'पठाउनुहोस्');
    expect(find.text('यो आवश्यक छ।'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'क');
    await tap(tester, 'पठाउनुहोस्');
    expect(find.text('कम्तीमा 3 अक्षर।'), findsOneWidget);
    expect(host.word(UiWord.next), 'Next', reason: 'nothing said is not a translation');

    // Offline, in the language that was used, and not in another.
    final again = Nepali({'p': form}, language: 'ne')..offline = true;
    expect(PixavelClient(again, cache: cache).ready('p'), isNotNull);
    expect(again.word(UiWord.required), 'यो आवश्यक छ।');
    final other = Nepali({'p': form}, language: 'en')..offline = true;
    expect(PixavelClient(other, cache: cache).ready('p'), isNull);
    expect(other.word(UiWord.required), 'This is required.');
  });
}
