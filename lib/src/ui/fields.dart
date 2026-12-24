import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import 'control.dart';
import 'fitted_row.dart';
import 'node_view.dart';

/// Something to type in.
class TextInput extends StatefulWidget {
  const TextInput(this.b, {super.key});
  final UiBuild b;

  @override
  State<TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<TextInput> {
  late final _controller = TextEditingController(text: asText(widget.b.model));
  bool _isHidden = true;

  @override
  void didUpdateWidget(TextInput old) {
    super.didUpdateWidget(old);
    // Only when something else changed the value; while typing they already agree, and
    // setting it again would move the cursor.
    final value = asText(widget.b.model);
    if (value != _controller.text) _controller.text = value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _eye() => IconButton(
    icon: Icon(_isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
    tooltip: widget.b.host.word(_isHidden ? UiWord.show : UiWord.hide),
    onPressed: () => setState(() => _isHidden = !_isHidden),
  );

  @override
  Widget build(BuildContext context) {
    final b = widget.b, icon = b.icon(), isSecret = b.flag('secret');
    final keyboard = b.string('keyboard'), isMultiline = keyboard == 'multiline';
    return UiControl(
      b,
      builder: (decoration, changed) => TextField(
        controller: _controller,
        decoration: decoration.copyWith(
          prefixIcon: icon == null ? null : Icon(icon),
          prefixText: b.string('prefix'),
          suffixText: b.string('suffix'),
          suffixIcon: isSecret ? _eye() : null,
        ),
        enabled: decoration.enabled,
        onChanged: changed,
        onSubmitted: b.has('submit') ? (text) => b.run('submit', text) : null,
        textInputAction: isMultiline
            ? TextInputAction.newline
            : b.has('submit')
            ? TextInputAction.done
            : TextInputAction.next,
        maxLength: b.number('limit')?.toInt(),
        obscureText: isSecret && _isHidden,
        autocorrect: !isSecret,
        enableSuggestions: !isSecret,
        autofillHints: [?_autofill[b.string('autofill')]],
        minLines: isMultiline ? 3 : null,
        maxLines: isMultiline ? 5 : 1,
        keyboardType: switch (keyboard) {
          'number' => const TextInputType.numberWithOptions(decimal: true, signed: true),
          'email' => TextInputType.emailAddress,
          'phone' => TextInputType.phone,
          'url' => TextInputType.url,
          'multiline' => TextInputType.multiline,
          _ => TextInputType.text,
        },
      ),
    );
  }

  static const _autofill = {
    'name': AutofillHints.name,
    'email': AutofillHints.email,
    'phone': AutofillHints.telephoneNumber,
    'username': AutofillHints.username,
    'password': AutofillHints.password,
    'new-password': AutofillHints.newPassword,
    'code': AutofillHints.oneTimeCode,
    'address': AutofillHints.fullStreetAddress,
  };
}

/// Looks like a field and opens something to choose from.
class PickerBox extends StatelessWidget {
  const PickerBox({
    required this.decoration,
    required this.icon,
    required this.text,
    required this.onTap,
    this.onClear,
    super.key,
  });

  final InputDecoration decoration;
  final IconData icon;

  /// What is chosen, or empty.
  final String text;
  final VoidCallback onTap;

  /// Given when choosing nothing is fine.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: decoration.enabled ? onTap : null,
    child: InputDecorator(
      isEmpty: text.isEmpty,
      decoration: decoration.copyWith(
        suffixIcon: text.isEmpty || onClear == null || !decoration.enabled
            ? Icon(icon)
            : IconButton(icon: const Icon(Icons.close), onPressed: onClear),
      ),
      // Also when it is empty, and in the style of a text field, so that both are one height.
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(color: decoration.enabled ? null : Theme.of(context).disabledColor),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

/// Clears the choice, for a control that may be empty.
VoidCallback? clearer(UiBuild b, ValueChanged<Object?> changed) => b.flag('clearable') ? () => changed(null) : null;

/// Keeps `2026-12-24`, which means the same day in every time zone.
Widget dateInput(UiBuild b) => UiControl(
  b,
  builder: (decoration, changed) => PickerBox(
    decoration: decoration,
    icon: Icons.calendar_today_outlined,
    text: switch (asText(b.model)) {
      '' => '',
      final day => b.host.format('date', day),
    },
    onClear: clearer(b, changed),
    onTap: () async {
      final day = await _pickDay(b);
      if (day != null && b.context.mounted) changed(day.toIso8601String().substring(0, 10));
    },
  ),
);

Future<DateTime?> _pickDay(UiBuild b) async {
  final first = DateTime.tryParse(b.text('min')) ?? DateTime(1900);
  final last = DateTime.tryParse(b.text('max')) ?? DateTime(2200);
  if (last.isBefore(first)) return null;

  // The picker refuses to open on a day it does not offer.
  var initial = DateTime.tryParse(asText(b.model)) ?? DateTime.now();
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;
  return showDatePicker(context: b.context, initialDate: initial, firstDate: first, lastDate: last);
}

/// Keeps `09:05`, on a 24 hour clock.
Widget timeInput(UiBuild b) {
  final parts = asText(b.model).split(':'), hour = int.tryParse(parts.first), minute = int.tryParse(parts.last);
  final time = parts.length < 2 || hour == null || minute == null || hour > 23 || minute > 59
      ? null
      : TimeOfDay(hour: hour, minute: minute);
  return UiControl(
    b,
    builder: (decoration, changed) => PickerBox(
      decoration: decoration,
      icon: Icons.schedule,
      text: time?.format(b.context) ?? '',
      onClear: clearer(b, changed),
      onTap: () async {
        final picked = await showTimePicker(context: b.context, initialTime: time ?? TimeOfDay.now());
        if (picked == null || !b.context.mounted) return;
        String two(int n) => '$n'.padLeft(2, '0');
        changed('${two(picked.hour)}:${two(picked.minute)}');
      },
    ),
  );
}

/// One or more files. The app picks and uploads them in its native action `pick_file`,
/// and what that returns is kept: `{name, ...}`, or a list of them. While it uploads, the
/// action may call `args['progress']` with how much is done, from 0 to 1.
class FileInput extends StatefulWidget {
  const FileInput(this.b, {super.key});
  final UiBuild b;

  @override
  State<FileInput> createState() => _FileInputState();
}

class _FileInputState extends State<FileInput> {
  bool _isBusy = false;
  int? _percent;

  void _progress(double done) {
    final percent = done.isFinite ? (done.clamp(0, 1) * 100).floor() : null;
    if (mounted && _isBusy && percent != _percent) setState(() => _percent = percent);
  }

  Future<void> _pick(ValueChanged<Object?> changed) async {
    final b = widget.b, isMultiple = b.flag('multiple');
    setState(() => _isBusy = true);
    Object? picked;
    try {
      picked = await b.host.native(context, 'pick_file', {
        'accept': b.value('accept'),
        'multiple': isMultiple,
        'to': ?b.string('to'),
        'progress': _progress,
      });
    } catch (error, stack) {
      reportError(error, stack);
      if (mounted) b.host.toast(context, b.host.word(UiWord.failed), 'danger');
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _percent = null;
    });
    final files = picked is List ? picked : [?picked];
    if (files.isNotEmpty) changed(isMultiple ? [..._files(b.model), ...files] : files.first);
  }

  static List _files(Object? model) => model is List ? model : [if (truthy(model)) model];

  @override
  Widget build(BuildContext context) {
    final b = widget.b, files = _files(b.model), isMultiple = b.flag('multiple');
    return UiControl(
      b,
      isBox: false,
      builder: (decoration, changed) => InputDecorator(
        decoration: decoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, file) in files.indexed)
              FittedRow(
                children: [
                  const Icon(Icons.attach_file, size: 18),
                  const SizedBox(width: 8),
                  Grow(
                    child: Text(
                      asText(file is Map ? file['name'] : file),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: b.host.word(UiWord.remove),
                    onPressed: decoration.enabled ? () => changed(isMultiple ? ([...files]..removeAt(i)) : null) : null,
                  ),
                ],
              ),
            if (files.isEmpty || isMultiple)
              OutlinedButton.icon(
                onPressed: _isBusy || !decoration.enabled ? null : () => _pick(changed),
                icon: _isBusy
                    ? SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          value: switch (_percent) {
                            final percent? => percent / 100,
                            null => null,
                          },
                        ),
                      )
                    : const Icon(Icons.upload_file, size: 18),
                label: Text(_percent == null ? b.host.word(UiWord.add) : '$_percent%'),
              ),
          ],
        ),
      ),
    );
  }
}
