import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/json.dart';
import 'control.dart';
import 'fields.dart';
import 'fitted_row.dart';
import 'node_view.dart';

typedef _Option = ({Object? value, String label});

List<_Option> _options(UiBuild b) => [
  for (final option in asMaps(b.value('options')))
    (value: option['value'], label: asText(option['label'] ?? option['value'])),
];

/// Which values are chosen, as text: an API sends 5 and "5" for the same thing.
Set<String> _chosen(Object? model) => {
  for (final value in model is List ? model : [?model]) asText(value),
};

/// The new value after [option] was tapped.
Object? _choose(UiBuild b, Object? model, _Option option) {
  if (!b.flag('multiple')) return option.value;
  final key = asText(option.value), chosen = _chosen(model);
  return [
    for (final value in asList(model))
      if (asText(value) != key) value,
    if (!chosen.contains(key)) option.value,
  ];
}

/// Opens its options in a sheet, where any number of them scrolls and can be searched.
Widget selectInput(UiBuild b) {
  final options = _options(b), chosen = _chosen(b.model);
  return UiControl(
    b,
    builder: (decoration, changed) => PickerBox(
      decoration: decoration,
      icon: Icons.arrow_drop_down,
      text: [
        for (final option in options)
          if (chosen.contains(asText(option.value))) option.label,
      ].join(', '),
      onClear: clearer(b, changed),
      onTap: () => showModalBottomSheet<void>(
        context: b.context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _OptionSheet(b, options, changed),
      ),
    ),
  );
}

class _OptionSheet extends StatefulWidget {
  const _OptionSheet(this.b, this.options, this.changed);
  final UiBuild b;
  final List<_Option> options;
  final ValueChanged<Object?> changed;

  @override
  State<_OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<_OptionSheet> {
  /// More than this and a search is quicker than looking.
  static const _few = 8;

  late Object? _model = widget.b.model;
  late List<_Option> _shown = widget.options;

  void _search(String text) => setState(() {
    final wanted = text.toLowerCase();
    _shown = [
      for (final option in widget.options)
        if (option.label.toLowerCase().contains(wanted)) option,
    ];
  });

  void _tap(_Option option) {
    final value = _choose(widget.b, _model, option);
    widget.changed(value);
    if (widget.b.flag('multiple')) {
      setState(() => _model = value);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.b.host, many = widget.options.length > _few, chosen = _chosen(_model);
    final list = ListView.builder(
      shrinkWrap: !many,
      itemCount: _shown.length,
      itemBuilder: (_, i) => ListTile(
        title: Text(_shown[i].label),
        trailing: chosen.contains(asText(_shown[i].value)) ? const Icon(Icons.check) : null,
        onTap: () => _tap(_shown[i]),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (many)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: _search,
                  decoration: InputDecoration(hintText: host.word(UiWord.search), prefixIcon: const Icon(Icons.search)),
                ),
              ),
            Flexible(fit: many ? FlexFit.tight : FlexFit.loose, child: list),
            if (widget.b.flag('multiple'))
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(host.word(UiWord.done))),
              ),
          ],
        ),
      ),
    );
  }
}

/// One of a few, all visible, each with a line of its own.
Widget radioInput(UiBuild b) => UiControl(
  b,
  isBox: false,
  builder: (decoration, changed) {
    final chosen = asText(b.model), hasValue = b.model != null;
    return InputDecorator(
      decoration: decoration,
      child: Column(
        children: [
          for (final option in _options(b))
            _Choice(
              title: option.label,
              onTap: decoration.enabled ? () => changed(option.value) : null,
              isChosen: hasValue && asText(option.value) == chosen,
            ),
        ],
      ),
    );
  },
);

/// Drawn here, as Flutter has changed how its own radio is told about its group.
class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.onTap, required this.isChosen});
  final String title;
  final VoidCallback? onTap;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isChosen,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: FittedRow(
            children: [
              Icon(
                isChosen ? Icons.radio_button_checked : Icons.radio_button_off,
                color: onTap == null
                    ? Theme.of(context).disabledColor
                    : isChosen
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Grow(child: Text(title)),
            ],
          ),
        ),
      ),
    );
  }
}

Widget chipsInput(UiBuild b) => UiControl(
  b,
  isBox: false,
  builder: (decoration, changed) {
    final chosen = _chosen(b.model);
    return InputDecorator(
      decoration: decoration,
      child: Wrap(
        spacing: 8,
        children: [
          for (final option in _options(b))
            ChoiceChip(
              label: Text(option.label),
              selected: chosen.contains(asText(option.value)),
              onSelected: decoration.enabled ? (_) => changed(_choose(b, b.model, option)) : null,
            ),
        ],
      ),
    );
  },
);

/// Yes or no, with a line that can be tapped anywhere. A mistake is said below it, as with
/// any other control. Not Flutter's `SwitchListTile`, which fails where there is no room.
Widget _yesOrNo(UiBuild b, List<Widget> Function(Widget title, ValueChanged<bool?>? changed) line) => UiControl(
  b,
  isBox: false,
  builder: (decoration, changed) {
    final style = Theme.of(b.context).textTheme.bodyLarge, isOn = decoration.enabled;
    final title = Text(
      b.text('label'),
      style: isOn ? style : style?.copyWith(color: Theme.of(b.context).disabledColor),
    );
    return InputDecorator(
      // The label is beside the switch and not above it.
      decoration: InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        isDense: true,
        errorText: decoration.errorText,
        errorMaxLines: 3,
        helperText: decoration.helperText,
        helperMaxLines: 3,
        enabled: isOn,
      ),
      child: MergeSemantics(
        child: InkWell(
          onTap: isOn ? () => changed(!truthy(b.model)) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: FittedRow(children: line(title, isOn ? changed : null)),
          ),
        ),
      ),
    );
  },
);

Widget toggleInput(UiBuild b) =>
    _yesOrNo(b, (title, changed) => [Grow(child: title), Switch(value: truthy(b.model), onChanged: changed)]);

Widget checkInput(UiBuild b) =>
    _yesOrNo(b, (title, changed) => [Checkbox(value: truthy(b.model), onChanged: changed), Grow(child: title)]);

/// An amount between two others. State hears about it when the finger is lifted.
class SliderInput extends StatefulWidget {
  const SliderInput(this.b, {super.key});
  final UiBuild b;

  @override
  State<SliderInput> createState() => _SliderInputState();
}

class _SliderInputState extends State<SliderInput> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final b = widget.b, min = b.number('min') ?? 0, step = b.number('step') ?? 1;
    final top = b.number('max') ?? 100, max = top > min ? top : min + 1;
    final value = (_dragged ?? asNumber(b.model)?.toDouble() ?? min).clamp(min, max).toDouble();
    final text = '${asText(tidy(value))}${b.text('suffix')}';
    return UiControl(
      b,
      isBox: false,
      builder: (decoration, changed) => InputDecorator(
        decoration: decoration,
        child: FittedRow(
          children: [
            Grow(
              child: Slider(
                min: min,
                max: max,
                value: value,
                divisions: step > 0 ? ((max - min) / step).round().clamp(1, 10000) : null,
                label: text,
                onChanged: decoration.enabled ? (value) => setState(() => _dragged = value) : null,
                onChangeEnd: (value) {
                  _dragged = null;
                  changed(tidy(value));
                },
              ),
            ),
            Text(text, style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}

/// How many, with a button on both sides.
Widget counterInput(UiBuild b) {
  final value = asNumber(b.model) ?? 0, step = b.number('step') ?? 1;
  final min = b.number('min'), max = b.number('max');
  return UiControl(
    b,
    isBox: false,
    builder: (decoration, changed) {
      VoidCallback? to(num next) => !decoration.enabled || (min != null && next < min) || (max != null && next > max)
          ? null
          : () => changed(tidy(next));
      return InputDecorator(
        decoration: decoration,
        child: FittedRow(
          children: [
            IconButton.outlined(onPressed: to(value - step), icon: const Icon(Icons.remove)),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Text(
                asText(tidy(value)),
                textAlign: TextAlign.center,
                style: Theme.of(b.context).textTheme.titleMedium,
              ),
            ),
            IconButton.outlined(onPressed: to(value + step), icon: const Icon(Icons.add)),
          ],
        ),
      );
    },
  );
}
