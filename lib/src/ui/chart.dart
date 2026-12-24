import 'dart:math';

import 'package:flutter/material.dart';

import '../app/host.dart';
import '../core/expr.dart';
import '../core/json.dart';
import '../core/state.dart';
import 'node_view.dart';

/// One measure of a chart: its name and its value for every label.
typedef UiSeries = ({String name, List<double?> values});

/// What a chart shows, read from a list in state.
class ChartData {
  ChartData._(this.labels, this.series);

  factory ChartData.of(UiBuild b) {
    final items = asList(b.value('items')), label = (b.string('label') ?? 'label').split('.');
    return ChartData._(
      [for (final item in items) asText(readPath(item, label))],
      [
        for (final MapEntry(:key, :value) in asMap(b.value('series')).entries.take(_most))
          (
            name: asText(value),
            values: [
              for (final item in items)
                switch (asNumber(readPath(item, '$key'.split('.')))?.toDouble()) {
                  final value? when value.isFinite => value,
                  _ => null,
                },
            ],
          ),
      ],
    );
  }

  /// As many as there are colours that can be told apart.
  static const _most = 6;

  final List<String> labels;
  final List<UiSeries> series;

  bool get isEmpty => labels.isEmpty || series.every((s) => s.values.every((value) => value == null));
}

/// A chart of a list in state: columns, bars, a line or a ring.
Widget chart(UiBuild b) {
  final data = ChartData.of(b), host = b.host;
  final height = max(80.0, b.size('height') ?? 200);
  if (data.isEmpty) {
    // At least as high, so that the page does not jump when the numbers arrive.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Center(heightFactor: 1, child: host.buildMessage(b.context, host.word(UiWord.nothing))),
    );
  }

  String said(double value) {
    final format = b.string('format'), number = tidy(value);
    return format == null
        ? host.format('number', number)
        : b.scope.page.registry.formats[format]?.call(number) ?? host.format(format, number);
  }

  final all = b.theme.series(b.context);
  final colors = data.series.length == 1 ? [Theme.of(b.context).colorScheme.primary] : all;
  final kind = b.string('kind');
  final Widget drawn = switch (kind) {
    'bar' => _Bars(data, colors, said),
    'donut' => _Donut(data, all, said, height, host.word(UiWord.other)),
    _ => _Plot(data, colors, said, isLine: kind == 'line', height: height),
  };
  final isNamed = data.series.length > 1 && kind != 'donut';
  return Semantics(
    // The numbers themselves, for somebody who cannot see the shapes.
    label: [
      for (final (i, label) in data.labels.indexed.take(50))
        [
          label,
          for (final series in data.series)
            if (series.values[i] case final value?) isNamed ? '${series.name} ${said(value)}' : said(value),
        ].join(' '),
    ].join(', '),
    container: true,
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (isNamed)
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                for (final (i, series) in data.series.indexed) _Key(colors[i], series.name, isLine: kind == 'line'),
              ],
            ),
          drawn,
        ],
      ),
    ),
  );
}

/// The colour and the name of a series.
class _Key extends StatelessWidget {
  const _Key(this.color, this.name, {this.isLine = false});
  final Color color;
  final String name;
  final bool isLine;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(
        width: 12,
        height: isLine ? 3 : 12,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(isLine ? 2 : 3)),
      ),
      Flexible(
        child: Text(name, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}

/// Bars lying down, each with its name and its value: for names that are words.
class _Bars extends StatelessWidget {
  const _Bars(this.data, this.colors, this.said);
  final ChartData data;
  final List<Color> colors;
  final String Function(double) said;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Lengths cannot show less than nothing; the number beside them does.
    final most = data.series.expand((s) => s.values).fold(0.0, (most, value) => max(most, value ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (i, label) in data.labels.indexed)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              Text(label, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              for (final (s, series) in data.series.indexed)
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: most == 0 ? 0 : max(0, (series.values[i] ?? 0) / most),
                          child: Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: colors[s],
                              borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(4)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(minWidth: 40, maxWidth: MediaQuery.sizeOf(context).width * .3),
                      child: Text(
                        series.values[i] == null ? '–' : said(series.values[i]!),
                        style: text.labelMedium,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}

/// Parts of a whole, with every part named beside the ring.
class _Donut extends StatelessWidget {
  const _Donut(this.data, this.colors, this.said, this.height, this.other);
  final ChartData data;
  final List<Color> colors;
  final String Function(double) said;
  final double height;
  final String other;

  /// The biggest first, and the smallest together: more than a few cannot be told apart.
  List<({String name, double value})> get _parts {
    final values = data.series.first.values;
    final all = [
      for (final (i, label) in data.labels.indexed)
        if ((values[i] ?? 0) > 0) (name: label, value: values[i]!),
    ]..sort((a, b) => b.value.compareTo(a.value));
    if (all.length <= colors.length) return all;
    final kept = all.take(colors.length - 1).toList();
    return [...kept, (name: other, value: all.skip(kept.length).fold(0.0, (sum, part) => sum + part.value))];
  }

  @override
  Widget build(BuildContext context) {
    final parts = _parts, sum = parts.fold(0.0, (sum, part) => sum + part.value), text = Theme.of(context).textTheme;
    final surface = Theme.of(context).colorScheme.surface;
    return LayoutBuilder(
      builder: (context, room) {
        final isNarrow = room.maxWidth < 320, size = min(height, room.maxWidth * (isNarrow ? .8 : .45));
        final ring = SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _Ring([for (final part in parts) part.value], colors, surface),
            child: Center(
              child: SizedBox(
                width: size * .5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(said(sum), style: text.titleLarge),
                ),
              ),
            ),
          ),
        );
        final names = Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            for (final (i, part) in parts.indexed)
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Align(alignment: AlignmentDirectional.centerStart, child: _Key(colors[i], part.name)),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room.maxWidth * .25),
                    child: Text(
                      said(part.value),
                      style: text.labelMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
          ],
        );
        return isNarrow
            ? Column(spacing: 16, children: [ring, names])
            : Row(
                spacing: 24,
                children: [
                  ring,
                  Expanded(child: names),
                ],
              );
      },
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.values, this.colors, this.surface);
  final List<double> values;
  final List<Color> colors;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final sum = values.fold(0.0, (sum, value) => sum + value);
    if (sum <= 0 || size.isEmpty) return;
    final width = size.shortestSide * .16;
    final circle = Rect.fromCircle(center: size.center(Offset.zero), radius: (size.shortestSide - width) / 2);
    final gap = values.length > 1 ? 2 / circle.width * 2 : 0.0;
    var at = -pi / 2;
    for (final (i, value) in values.indexed) {
      final turn = value / sum * 2 * pi;
      if (turn > gap) {
        canvas.drawArc(
          circle,
          at + gap / 2,
          turn - gap,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = colors[i],
        );
      }
      at += turn;
    }
  }

  @override
  bool shouldRepaint(_Ring old) => values != old.values || colors != old.colors;
}

/// Columns or lines over a scale. Touching it, or a mouse over it, tells the numbers.
class _Plot extends StatefulWidget {
  const _Plot(this.data, this.colors, this.said, {required this.isLine, required this.height});
  final ChartData data;
  final List<Color> colors;
  final String Function(double) said;
  final bool isLine;
  final double height;

  @override
  State<_Plot> createState() => _PlotState();
}

class _PlotState extends State<_Plot> {
  int? _touched;

  @override
  Widget build(BuildContext context) {
    final data = widget.data, theme = Theme.of(context), colors = theme.colorScheme;
    final small = theme.textTheme.bodySmall!.copyWith(color: colors.onSurfaceVariant);
    final painter = _PlotPainter(
      data: data,
      colors: widget.colors,
      said: widget.said,
      isLine: widget.isLine,
      touched: _touched == null || _touched! >= data.labels.length ? null : _touched,
      style: small,
      scaler: MediaQuery.textScalerOf(context),
      grid: colors.outlineVariant.withAlpha(128),
      base: colors.outline,
      surface: colors.surface,
      direction: Directionality.of(context),
    );
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, room) {
          final plot = painter.plotIn(room.biggest);
          void touch(Offset at) {
            final i = plot.width <= 0
                ? null
                : ((at.dx - plot.left) / plot.width * data.labels.length).floor().clamp(0, data.labels.length - 1);
            if (i != _touched) setState(() => _touched = i);
          }

          final at = painter.touched;
          return MouseRegion(
            onHover: (event) => touch(event.localPosition),
            onExit: (_) => setState(() => _touched = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (tap) => touch(tap.localPosition),
              onHorizontalDragUpdate: (drag) => touch(drag.localPosition),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(child: CustomPaint(painter: painter)),
                  ),
                  if (at != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Align(
                        // It moves with the finger and stays inside.
                        alignment: Alignment(data.labels.length < 2 ? 0 : at / (data.labels.length - 1) * 2 - 1, -1),
                        child: IgnorePointer(child: _told(theme, at)),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _told(ThemeData theme, int at) => Material(
    elevation: 3,
    borderRadius: BorderRadius.circular(8),
    color: theme.colorScheme.surfaceContainerHighest,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(widget.data.labels[at], style: theme.textTheme.bodySmall),
          for (final (i, series) in widget.data.series.indexed)
            if (series.values[at] case final value?)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  if (widget.data.series.length > 1) Container(width: 12, height: 3, color: widget.colors[i]),
                  Flexible(child: Text(widget.said(value), style: theme.textTheme.labelLarge)),
                  if (widget.data.series.length > 1)
                    Flexible(child: Text(series.name, style: theme.textTheme.bodySmall)),
                ],
              ),
        ],
      ),
    ),
  );
}

class _PlotPainter extends CustomPainter {
  _PlotPainter({
    required this.data,
    required this.colors,
    required this.said,
    required this.isLine,
    required this.touched,
    required this.style,
    required this.scaler,
    required this.grid,
    required this.base,
    required this.surface,
    required this.direction,
  }) {
    final values = [for (final series in data.series) ...series.values.whereType<double>()];
    // Columns grow from nothing; a line may show a small change of something big.
    var low = values.reduce(min), high = values.reduce(max);
    if (!isLine || low > 0 && low < (high - low) * 2) low = min(low, 0);
    if (!isLine || high < 0) high = max(high, 0);
    if (low == high) high = low + max(1, low.abs() * .1);
    step = _round((high - low) / 4);
    from = (low / step).floor() * step;
    to = (high / step).ceil() * step;
    // Too big or too close together for a number to hold the steps.
    if (!(to > from) || !((to - from) / step < 20)) {
      from = low;
      to = high;
      step = high - low;
    }
  }

  final ChartData data;
  final List<Color> colors;
  final String Function(double) said;
  final bool isLine;
  final int? touched;
  final TextStyle style;
  final TextScaler scaler;
  final Color grid, base, surface;
  final TextDirection direction;
  late double from, to, step;

  /// 1, 2 or 5 with noughts: steps that people count in.
  static double _round(double rough) {
    final size = pow(10.0, (log(rough) / ln10).floor()).toDouble(), part = rough / size;
    return size *
        (part <= 1
            ? 1
            : part <= 2
            ? 2
            : part <= 5
            ? 5
            : 10);
  }

  List<double> get _ticks => [for (var i = 0; i <= ((to - from) / step).round(); i++) from + step * i];

  TextPainter _text(String text, double width) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: max(0, width));

  /// Long numbers take the room of the chart, so they are said short: 12K, 3.4M.
  String _short(double value) {
    final size = value.abs();
    for (final (much, letter) in const [(1e9, 'B'), (1e6, 'M'), (1e4, 'K')]) {
      if (size >= much) {
        final by = letter == 'K' ? 1e3 : much, part = value / by;
        return '${asText(tidy(double.parse(part.toStringAsFixed(1))))}$letter';
      }
    }
    return asText(tidy(double.parse(value.toStringAsFixed(3))));
  }

  /// Where the shapes go: the numbers stand to the left and the labels below.
  Rect plotIn(Size size) {
    final widest = [for (final tick in _ticks) _text(_short(tick), size.width * .3).width].fold(0.0, max);
    return Rect.fromLTRB(
      min(widest + 8, size.width),
      6,
      size.width,
      max(6, size.height - scaler.scale(style.fontSize ?? 12) * 1.4 - 6),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plot = plotIn(size), count = data.labels.length;
    if (plot.width <= 0 || plot.height <= 0) return;
    double y(double value) => plot.bottom - (value - from) / (to - from) * plot.height;
    final band = plot.width / count;
    double middle(int i) => plot.left + band * (i + .5);

    for (final tick in _ticks) {
      final at = y(tick), text = _text(_short(tick), plot.left);
      canvas.drawLine(
        Offset(plot.left, at),
        Offset(plot.right, at),
        Paint()
          ..color = tick.abs() < step / 1e6 ? base : grid
          ..strokeWidth = 1,
      );
      text.paint(canvas, Offset(plot.left - 8 - text.width, at - text.height / 2));
    }

    // As many labels as fit without touching.
    final widest = [for (final label in data.labels) _text(label, 96).width].fold(0.0, max) + 8;
    final every = max(1, (widest / band).ceil());
    for (var i = 0; i < count; i += every) {
      final text = _text(data.labels[i], max(band * every - 4, 24.0)), half = text.width / 2;
      final x = (middle(i) - half).clamp(plot.left, max(plot.left, plot.right - text.width)).toDouble();
      text.paint(canvas, Offset(x, plot.bottom + 6));
    }

    if (touched case final i? when isLine) {
      canvas.drawLine(Offset(middle(i), plot.top), Offset(middle(i), plot.bottom), Paint()..color = base);
    }
    isLine ? _lines(canvas, plot, y, middle) : _columns(canvas, y, band, middle);
  }

  void _columns(Canvas canvas, double Function(double) y, double band, double Function(int) middle) {
    final many = data.series.length, room = band * .72;
    final gap = many > 1 ? min(2.0, room / many / 4) : 0.0, width = min(24.0, (room - gap * (many - 1)) / many);
    if (width <= 0) return;
    final zero = y(from > 0 ? from : 0);
    for (var i = 0; i < data.labels.length; i++) {
      final start = middle(i) - (width * many + gap * (many - 1)) / 2;
      for (final (s, series) in data.series.indexed) {
        final value = series.values[i];
        if (value == null || value == 0) continue;
        final end = y(value), left = start + s * (width + gap), round = Radius.circular(min(4, width / 2));
        final isUp = end <= zero;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, min(end, zero), left + width, max(end, zero)),
            topLeft: isUp ? round : Radius.zero,
            topRight: isUp ? round : Radius.zero,
            bottomLeft: isUp ? Radius.zero : round,
            bottomRight: isUp ? Radius.zero : round,
          ),
          Paint()..color = touched == null || touched == i ? colors[s] : colors[s].withAlpha(110),
        );
      }
    }
  }

  void _lines(Canvas canvas, Rect plot, double Function(double) y, double Function(int) middle) {
    for (final (s, series) in data.series.indexed) {
      final color = colors[s], line = Path(), points = <Offset>[];
      var isOpen = false;
      void wash() {
        // A light wash below a line that is alone; several would only make mud.
        if (data.series.length > 1 || points.length < 2) return;
        final area = Path()
          ..addPolygon([Offset(points.first.dx, plot.bottom), ...points, Offset(points.last.dx, plot.bottom)], true);
        canvas.drawPath(area, Paint()..color = color.withAlpha(26));
      }

      Offset? last;
      for (final (i, value) in series.values.indexed) {
        // A value nobody knows is a gap and not a nought.
        if (value == null) {
          wash();
          points.clear();
          isOpen = false;
          continue;
        }
        final at = last = Offset(middle(i), y(value));
        isOpen ? line.lineTo(at.dx, at.dy) : line.moveTo(at.dx, at.dy);
        isOpen = true;
        points.add(at);
      }
      wash();
      canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      final dot = touched == null
          ? last
          : series.values[touched!] == null
          ? null
          : Offset(middle(touched!), y(series.values[touched!]!));
      if (dot != null) {
        canvas.drawCircle(dot, 6, Paint()..color = surface);
        canvas.drawCircle(dot, 4, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_PlotPainter old) => true;
}
