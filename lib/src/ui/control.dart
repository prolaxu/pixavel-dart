import 'package:flutter/material.dart';

import 'node_view.dart';
import 'rules.dart';

/// The frame around a control: its label, its rules and what is wrong with it. Use it for
/// controls of your own as well, and they check and complain like the rest.
///
/// Flutter's own `TextFormField` tells the whole form about every key, and the form then
/// rebuilds every field in it. This one looks at state when it is asked, so that typing
/// stays with the field that is typed in.
class UiControl extends StatelessWidget {
  const UiControl(this.b, {required this.builder, this.isBox = true, super.key});

  final UiBuild b;

  /// False for a control that is no box to type in, as a row of chips: its label stands
  /// above it and there is no line around.
  final bool isBox;

  /// [changed] stores a new value.
  final Widget Function(InputDecoration decoration, ValueChanged<Object?> changed) builder;

  String? _mistake() => b.flag('disabled')
      ? null
      : checkRules(b.scope.page.registry, b.host, b.value('rules'), b.model, messages: b.value('messages'));

  @override
  Widget build(BuildContext context) => FormField<void>(
    validator: (_) => _mistake(),
    builder: (field) {
      final decoration = InputDecoration(
        labelText: b.string('label'),
        hintText: b.string('hint'),
        helperText: b.string('helper'),
        helperMaxLines: 3,
        // Once pointed out, a mistake is looked at again with every change, whoever makes it.
        errorText: (field.hasError ? _mistake() : null) ?? b.error,
        errorMaxLines: 3,
        enabled: !b.flag('disabled'),
        border: const OutlineInputBorder(),
      );
      return builder(
        isBox
            ? decoration
            : decoration.copyWith(
                border: InputBorder.none,
                contentPadding: EdgeInsets.only(top: b.string('label') == null ? 0 : 8),
                isDense: true,
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
        b.change,
      );
    },
  );
}
