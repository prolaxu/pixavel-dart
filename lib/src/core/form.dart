import 'dart:async';

import 'package:flutter/material.dart';

import '../ui/control.dart';

/// What was typed into a page or a popup, and whether it is right.
///
/// A page has one, and every popup over it has its own, so that a popup is checked and
/// closed without touching what is below it.
class UiForm extends ChangeNotifier {
  UiForm({this.confirmLeave = false});

  /// Ask before leaving with changes that were not saved.
  final bool confirmLeave;

  /// Around all of the form's fields.
  final GlobalKey key = GlobalKey();

  final Set<String> _touched = {};
  final Set<UiParts> _parts = {};

  bool get isDirty => _touched.isNotEmpty;

  /// Whether going back may simply close it.
  bool get canPop => !(confirmLeave && isDirty) && !_parts.any((part) => part.canGoBack);

  /// The person changed what is at [path].
  void touch(String path) {
    if (_touched.add(path) && _touched.length == 1) notifyListeners();
  }

  /// Everything the person changed is stored now.
  void saved() {
    if (!isDirty) return;
    _touched.clear();
    notifyListeners();
  }

  /// Whether the person changed anything at, in or around [path].
  bool isEdited(String path) =>
      _touched.any((other) => other == path || other.startsWith('$path.') || path.startsWith('$other.'));

  void addParts(UiParts parts) {
    _parts.add(parts);
    // Fields are added while drawing, when nobody can be told anything yet.
    WidgetsBinding.instance.addPostFrameCallback((_) => partsChanged());
  }

  void removeParts(UiParts parts) => _parts.remove(parts);

  void partsChanged() {
    if (key.currentContext != null) notifyListeners();
  }

  /// One step back in a form with steps. False when there is none, so the form may close.
  bool goBack() {
    for (final part in _parts.toList().reversed) {
      if (part.canGoBack) {
        part.goBack();
        return true;
      }
    }
    return false;
  }

  /// Checks every field, also those behind a tab nobody opened, and goes to the first one
  /// that is wrong. With [within], only the fields in there.
  Future<bool> check({BuildContext? within}) async {
    final root = within ?? key.currentContext;
    if (root == null) return true;
    await _openAll(within);
    if (!root.mounted) return false;

    BuildContext? first;
    _visit(root, (element) {
      if (element is StatefulElement && element.state is FormFieldState) {
        if (!(element.state as FormFieldState).validate()) first ??= element;
      }
    });
    if (first != null) await _show(first!);
    return first == null;
  }

  /// Goes to the first field the server complained about.
  Future<void> showMistake() async {
    await _openAll(null);
    final root = key.currentContext;
    if (root == null || !root.mounted) return;
    BuildContext? first;
    _visit(root, (element) {
      if (element.widget case UiControl(:final b) when first == null && b.error != null) first = element;
    });
    if (first != null) await _show(first!);
  }

  /// A part opens on the next frame, and may have parts of its own.
  Future<void> _openAll(BuildContext? within) async {
    while (within?.mounted ?? true) {
      var isNew = false;
      for (final part in _parts.toList()) {
        // ignore: use_build_context_synchronously, it is the loop above that looks
        if (part.mounted && (within == null || _isIn(part.context, within))) isNew = part.openAll() || isNew;
      }
      if (!isNew) return;
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  static bool _isIn(BuildContext context, BuildContext around) {
    var found = false;
    context.visitAncestorElements((element) => !(found = element == around));
    return found;
  }

  /// In the order they are on screen.
  static void _visit(BuildContext root, void Function(Element element) found) {
    void visit(Element element) {
      found(element);
      element.visitChildren(visit);
    }

    root.visitChildElements(visit);
  }

  static Future<void> _scrollTo(BuildContext field) async {
    const time = Duration(milliseconds: 250), curve = Curves.easeOut;
    await Scrollable.ensureVisible(field, alignment: .2, duration: time, curve: curve);
    if (!field.mounted) return;
    // The message has grown out of the field meanwhile, maybe below the edge.
    await Scrollable.ensureVisible(
      field,
      duration: time,
      curve: curve,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  /// Opens the tabs and steps [field] is behind, and scrolls to it.
  Future<void> _show(BuildContext field) async {
    int? index;
    var isHidden = false;
    field.visitAncestorElements((element) {
      if (element.widget case UiPart part) index = part.index;
      if (element is StatefulElement && element.state is UiParts && index != null) {
        isHidden = (element.state as UiParts).show(index!) || isHidden;
      }
      return element != key.currentContext;
    });
    if (isHidden) await WidgetsBinding.instance.endOfFrame;
    if (!field.mounted) return;
    unawaited(_scrollTo(field));
  }
}

/// Something that shows one of its parts at a time: tabs, or steps.
mixin UiParts<T extends StatefulWidget> on State<T> {
  /// Builds every part that has fields in it. False when all of them were there already.
  bool openAll();

  /// Shows one part. False when it is on screen already.
  bool show(int index);

  /// Whether going back means a part here, and not out of the page.
  bool get canGoBack => false;
  void goBack() {}
}

/// Around one of the parts, to know it again from inside.
class UiPart extends StatelessWidget {
  const UiPart({required this.index, required this.isShown, required this.child, super.key});

  final int index;
  final bool isShown;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !isShown,
    child: TickerMode(enabled: isShown, child: child),
  );
}
