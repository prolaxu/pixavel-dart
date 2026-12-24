import 'package:flutter/material.dart';

import '../ui/fitted_row.dart';

/// A page in parts, for a host that builds its own frame around it.
class UiPageParts {
  const UiPageParts({
    required this.name,
    required this.title,
    required this.body,
    required this.scrolls,
    this.actions = const [],
    this.footer,
    this.onRefresh,
    this.options = const {},
  });

  final String name;
  final Widget title;
  final Widget body;

  /// The body scrolls by itself and must get a height. Otherwise it is as high as what is
  /// in it, and the frame is to make it scroll.
  final bool scrolls;
  final List<Widget> actions;
  final Widget? footer;

  /// Loads the page's data again; null when it loads nothing.
  final Future<void> Function()? onRefresh;

  /// What the page's `options()` says, for the frame alone.
  final Map<String, dynamic> options;
}

/// The frame a page has by default: a title bar, the body and a footer above the keyboard.
class PageFrame extends StatelessWidget {
  const PageFrame(this.parts, {super.key});

  final UiPageParts parts;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: parts.title,
      actions: [
        if (parts.actions.isNotEmpty)
          ConstrainedBox(
            // However long their words are, some of the title stays.
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .6),
            child: FittedRow(children: parts.actions),
          ),
      ],
    ),
    body: SafeArea(top: false, bottom: parts.footer == null, child: ScrollingBody(parts)),
    bottomNavigationBar: parts.footer == null
        ? null
        : Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: ConstrainedBox(
                // The page itself has to be seen as well.
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .6),
                child: SingleChildScrollView(child: parts.footer),
              ),
            ),
          ),
  );
}

/// A page's body, scrolling and pulled down to load again. For any frame.
class ScrollingBody extends StatelessWidget {
  const ScrollingBody(this.parts, {super.key});

  final UiPageParts parts;

  /// Kept by the page, so that a new version of it opens where the old one was.
  static const _place = PageStorageKey('pixavel/body');

  @override
  Widget build(BuildContext context) {
    if (parts.scrolls) return parts.body;
    final onRefresh = parts.onRefresh;
    if (onRefresh == null) return SingleChildScrollView(key: _place, child: parts.body);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(key: _place, physics: const AlwaysScrollableScrollPhysics(), child: parts.body),
    );
  }
}
