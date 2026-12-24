import 'dart:async';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/form.dart';

/// Stands around the fields of a page or popup, and decides what "back" does there.
class FormScope extends StatelessWidget {
  const FormScope({required this.form, required this.host, required this.child, super.key});

  final UiForm form;
  final PixavelHost host;
  final Widget child;

  static UiForm? of(BuildContext context) => context.getInheritedWidgetOfExactType<_FormMarker>()?.form;

  Future<void> _back(BuildContext context) async {
    if (form.goBack()) return;
    if (await mayLeave(context, form, host) && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => _FormMarker(
    form: form,
    child: AutofillGroup(
      child: ListenableBuilder(
        listenable: form,
        builder: (context, child) => PopScope(
          // The newer name for this is not in the oldest Flutter we support.
          // ignore: deprecated_member_use
          canPop: form.canPop || !TickerMode.of(context), // behind another tab of the app
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_back(context));
          },
          child: child!,
        ),
        child: KeyedSubtree(key: form.key, child: child),
      ),
    ),
  );
}

class _FormMarker extends InheritedWidget {
  const _FormMarker({required this.form, required super.child});
  final UiForm form;

  @override
  bool updateShouldNotify(_FormMarker old) => form != old.form;
}

/// True when there is nothing to lose, or the person says so.
Future<bool> mayLeave(BuildContext context, UiForm form, PixavelHost host) async =>
    !(form.confirmLeave && form.isDirty) ||
    await ask(
      context,
      host,
      title: host.word(UiWord.discardTitle),
      yes: host.word(UiWord.discard),
      no: host.word(UiWord.stay),
      danger: true,
    );

Future<bool> ask(
  BuildContext context,
  PixavelHost host, {
  required String title,
  String? message,
  String? yes,
  String? no,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        scrollable: true,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(no ?? host.word(UiWord.no))),
          TextButton(
            style: danger ? TextButton.styleFrom(foregroundColor: host.theme.tone(context, 'danger')) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes ?? host.word(UiWord.yes)),
          ),
        ],
      ),
    ) ??
    false;
