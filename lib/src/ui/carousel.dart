import 'dart:async';

import 'package:flutter/material.dart';

import '../core/json.dart';
import 'node_view.dart';

/// Slides, one at a time, with dots below. They may turn by themselves until somebody
/// turns one: from then on they are being read.
class Carousel extends StatefulWidget {
  const Carousel(this.b, {super.key});
  final UiBuild b;

  @override
  State<Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<Carousel> {
  static const _turning = Duration(milliseconds: 350);

  final _pages = PageController();
  Timer? _timer;
  double? _seconds;
  int _shown = 0;
  bool _isTouched = false;

  UiBuild get b => widget.b;

  /// Entries of a list for a template, or null when the slides are the children.
  List? get _items => b.node.props.containsKey('items') ? asList(b.value('items')) : null;
  int get _count => b.node.children.isEmpty ? 0 : _items?.length ?? b.node.children.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(Carousel old) {
    super.didUpdateWidget(old);
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _start() {
    final every = b.number('every');
    // Less than two seconds cannot be read, and some people ask their phone not to move.
    final seconds = every == null || !every.isFinite || every < 2 || MediaQuery.disableAnimationsOf(context)
        ? null
        : every;
    if (seconds == _seconds) return;
    _seconds = seconds;
    _timer?.cancel();
    _timer = seconds == null ? null : Timer.periodic(Duration(milliseconds: (seconds * 1000).round()), (_) => _turn());
  }

  void _turn() {
    // Not behind another page or tab, where nobody sees it.
    // ignore: deprecated_member_use
    final isSeen = (ModalRoute.of(context)?.isCurrent ?? true) && TickerMode.getNotifier(context).value;
    if (_isTouched || !isSeen || _count < 2 || !_pages.hasClients) return;
    unawaited(_pages.animateToPage((_shown + 1) % _count, duration: _turning, curve: Curves.easeInOut));
  }

  @override
  Widget build(BuildContext context) {
    final count = _count, items = _items, ratio = b.number('ratio') ?? 2;
    if (count == 0) return const SizedBox.shrink();
    final shown = _shown.clamp(0, count - 1), colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: ratio.isFinite && ratio > 0 ? ratio : 2,
          child: Listener(
            onPointerDown: (_) => _isTouched = true,
            child: PageView.builder(
              controller: _pages,
              itemCount: count,
              onPageChanged: (i) => setState(() => _shown = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Slide(
                  isPicture: const {'image', 'cover'}.contains(b.node.children[items == null ? i : 0].type),
                  radius: b.theme.radius,
                  child: items == null ? b.children[i] : b.template({'item': items[i], 'index': i}),
                ),
              ),
            ),
          ),
        ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              label: '${shown + 1} / $count',
              child: SizedBox(
                height: 8,
                child: count > 12
                    ? Text('${shown + 1} / $count', style: const TextStyle(fontSize: 8, height: 1))
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          for (var i = 0; i < count; i++)
                            AnimatedContainer(
                              duration: _turning,
                              width: i == shown ? 20 : 8,
                              decoration: BoxDecoration(
                                color: i == shown ? colors.primary : colors.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// All slides are one size: a picture fills it, and anything longer is cut off at the
/// bottom instead of failing.
class _Slide extends StatelessWidget {
  const _Slide({required this.radius, required this.isPicture, required this.child});

  /// It fills the slide, and does not have a height of its own.
  final bool isPicture;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: LayoutBuilder(
      builder: (context, room) => SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: room.maxHeight, minWidth: room.maxWidth),
          child: isPicture ? SlideHeight(height: room.maxHeight, child: child) : child,
        ),
      ),
    ),
  );
}

/// How high the slide around a piece is, for a picture that is to fill it.
class SlideHeight extends InheritedWidget {
  const SlideHeight({required this.height, required super.child, super.key});
  final double height;

  static double? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SlideHeight>()?.height;

  @override
  bool updateShouldNotify(SlideHeight old) => height != old.height;
}

/// A picture with words over it: the top of a home page, a category, an offer.
Widget cover(UiBuild b) {
  final slide = SlideHeight.of(b.context), height = slide ?? b.size('height') ?? 180, url = b.text('url');
  final scheme = ColorScheme.fromSeed(seedColor: Theme.of(b.context).colorScheme.primary, brightness: Brightness.dark);
  final dark = ThemeData(colorScheme: scheme);
  return ClipRRect(
    borderRadius: BorderRadius.circular(b.theme.radius),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // What is seen until the picture is there, or when there is none.
          ColoredBox(color: scheme.primaryContainer),
          if (url.isNotEmpty)
            Image.network(
              b.host.imageUrl(url),
              fit: BoxFit.cover,
              cacheWidth: (MediaQuery.sizeOf(b.context).width * MediaQuery.devicePixelRatioOf(b.context)).round(),
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          // White words can be read on any picture with this below them.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x33000000), Color(0xB3000000)],
              ),
            ),
          ),
          Theme(
            data: dark,
            child: Material(
              type: MaterialType.transparency,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: SingleChildScrollView(
                  reverse: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: b.children,
                  ),
                ),
              ),
            ),
          ),
          if (b.has('tap'))
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: b.on('tap')),
              ),
            ),
        ],
      ),
    ),
  );
}
