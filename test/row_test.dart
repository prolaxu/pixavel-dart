import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Rows with controls in them: what stands beside a box stays in line with it.
void main() {
  Finder boxed(String label) => find.widgetWithText(InputDecorator, label);

  testWidgets('a message below one box does not move the box beside it', (tester) async {
    await open(
      tester,
      TestHost({
        'p': page(
          node(
            'row',
            children: [
              node(
                'field',
                model: 'state.a',
                props: {
                  'label': 'A',
                  'rules': ['required'],
                },
              ),
              node('select', model: 'state.b', props: {'label': 'B', 'options': []}),
              node('button', props: {'icon': 'delete', 'kind': 'text'}),
            ],
          ),
          state: {'a': '', 'b': null},
          footer: button('Save', [
            {'do': 'request', 'method': 'POST', 'url': 'api/x', 'validate': true},
          ]),
        ),
      }),
    );
    void inLine() {
      expect(tester.getTopLeft(boxed('A')).dy, tester.getTopLeft(boxed('B')).dy);
      expect(tester.getCenter(find.byIcon(Icons.delete_outline)).dy, tester.getCenter(boxed('B')).dy);
    }

    expect(tester.getSize(boxed('A')).height, tester.getSize(boxed('B')).height);
    inLine();
    await tap(tester, 'Save');
    expect(find.text('This is required.'), findsOneWidget);
    inLine();
  });

  testWidgets('a short text at the end leaves its room to the buttons', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(
      tester,
      TestHost({
        'p': page(
          node(
            'row',
            children: [
              node('button', props: {'label': 'Note', 'icon': 'edit', 'kind': 'text'}),
              node('button', props: {'icon': 'copy', 'kind': 'text'}),
              node('button', props: {'icon': 'delete', 'kind': 'text'}),
              node('text', props: {'text': 'Rs. 180', 'grow': true}),
            ],
          ),
        ),
      }),
    );
    final note = tester.renderObject<RenderParagraph>(find.text('Note'));
    expect(note.didExceedMaxLines, isFalse);
    expect(note.size.width, note.getMaxIntrinsicWidth(double.infinity));
  });

  testWidgets('a badge in a column is as wide as its word', (tester) async {
    await open(
      tester,
      TestHost({
        'p': page(
          node(
            'column',
            children: [
              node('badge', props: {'text': 'Paid'}),
              node('text', props: {'text': 'x'}),
            ],
          ),
        ),
      }),
    );
    final badge = find.ancestor(of: find.text('Paid'), matching: find.byType(DecoratedBox)).first;
    expect(tester.getSize(badge).width, tester.getSize(find.text('Paid')).width + 20);
  });
}
