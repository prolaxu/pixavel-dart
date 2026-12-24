import 'package:flutter/material.dart';

import '../app/plugin.dart';
import 'as_wide.dart';
import 'carousel.dart';
import 'chart.dart';
import 'choices.dart';
import 'fields.dart';
import 'fitted_row.dart';
import 'lookup.dart';
import 'messages.dart';
import 'node_view.dart';
import 'parts.dart';
import 'remote_list.dart';
import 'repeating.dart';
import 'sideways.dart';
import 'table.dart';

/// The built-in pieces, one for each name under `pieces` in spec/page.schema.json.
final Map<String, UiBuilder> builtInComponents = {
  // Layout
  'column': (b) => _padded(b, _column(b)),
  'row': (b) => _padded(b, _row(b)),
  'wrap': (b) => Wrap(
    spacing: b.space('gap'),
    runSpacing: b.space('gap'),
    crossAxisAlignment: WrapCrossAlignment.center,
    children: b.children,
  ),
  'card': _card,
  'scroll': _scroll,
  'divider': (b) => const Divider(height: 1),
  'spacer': (b) => SizedBox.square(dimension: b.space('size')),
  // Content
  'text': _text,
  'icon': (b) => Icon(b.icon('name'), color: b.tone(), size: b.size('size')),
  'image': _image,
  'avatar': _avatar,
  'badge': _badge,
  'tile': _tile,
  'empty': (b) =>
      CenteredMessage(b.text('title'), message: b.string('message'), icon: b.icon(), action: b.slot('action')),
  'loader': (b) => b.host.buildLoading(b.context),
  'progress': _progress,
  'button': _button,
  // Controls
  'field': TextInput.new,
  'date': dateInput,
  'select': selectInput,
  'toggle': toggleInput,
  'chips': chipsInput,
  'radio': radioInput,
  'check': checkInput,
  'slider': SliderInput.new,
  'counter': counterInput,
  'time': timeInput,
  'file': FileInput.new,
  'lookup': lookupInput,
  // Repeating
  'each': Each.new,
  'list': RemoteList.new,
  'tabs': Tabs.new,
  'steps': Steps.new,
  'table': (b) => AsWide(child: DataGrid(b)),
  // For home pages
  'carousel': (b) => AsWide(child: Carousel(b)),
  'cover': cover,
  'chart': (b) => AsWide(child: chart(b)),
};

/// Pieces that take whatever width they are given. In a row they share what the others
/// leave.
const widePieces = {
  'column',
  'row',
  'card',
  'divider',
  'tile',
  'empty',
  'field',
  'date',
  'select',
  'toggle',
  'chips',
  'radio',
  'check',
  'slider',
  'time',
  'file',
  'lookup',
  'steps',
  'each',
  'list',
  'tabs',
  'scroll',
  'progress',
  'table',
  'carousel',
  'cover',
  'chart',
};

Widget _column(UiBuild b) => Column(
  mainAxisSize: b.node.fills ? MainAxisSize.max : MainAxisSize.min,
  crossAxisAlignment: _align(b, CrossAxisAlignment.stretch),
  children: b.childrenIn(Axis.vertical),
);

/// Pieces with a box to type in or choose from, and room for a message below it.
const _boxes = {'field', 'date', 'time', 'select', 'lookup'};

Widget _row(UiBuild b) {
  // A message below one box must not push it out of line with the box beside it.
  final hasBox = b.node.children.any((child) => _boxes.contains(child.type));
  return FittedRow(
    align: _align(b, hasBox ? CrossAxisAlignment.start : CrossAxisAlignment.center),
    line: hasBox && b.string('align') == null ? _boxHeight : 0,
    children: b.childrenIn(Axis.horizontal),
  );
}

const _boxHeight = 56.0;

CrossAxisAlignment _align(UiBuild b, CrossAxisAlignment otherwise) => switch (b.string('align')) {
  'start' => CrossAxisAlignment.start,
  'center' => CrossAxisAlignment.center,
  'end' => CrossAxisAlignment.end,
  _ => otherwise,
};

Widget _padded(UiBuild b, Widget child) {
  final pad = b.space('pad');
  final padded = pad == 0 ? child : Padding(padding: EdgeInsets.all(pad), child: child);
  return b.has('tap') ? InkWell(onTap: b.on('tap'), child: padded) : padded;
}

Widget _card(UiBuild b) => Card(
  margin: EdgeInsets.zero,
  clipBehavior: Clip.antiAlias,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(b.theme.radius)),
  child: _padded(b, _column(b)),
);

Widget _text(UiBuild b) {
  final maxLines = b.number('maxLines')?.toInt();
  final text = Text(
    b.text('text'),
    style: b.theme.text(b.context, b.string('style')).copyWith(color: b.tone()),
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    textAlign: switch (b.string('align')) {
      'center' => TextAlign.center,
      'end' => TextAlign.end,
      _ => null,
    },
  );
  return b.has('tap') ? InkWell(onTap: b.on('tap'), child: text) : text;
}

/// A size in the image's own pixels, so that a photo is decoded as big as it is shown
/// and not as big as it was taken.
int? _pixels(UiBuild b, double? size) =>
    size == null || !size.isFinite ? null : (size * MediaQuery.devicePixelRatioOf(b.context)).round();

Widget _image(UiBuild b) {
  // In a slide of a carousel it is as big as the slide.
  final slide = SlideHeight.of(b.context);
  final url = b.text('url');
  final width = slide == null ? b.size('width') : double.infinity, height = slide ?? b.size('height');
  final blank = SizedBox(width: width, height: height);
  Widget image = url.isEmpty
      ? blank
      : Image.network(
          b.host.imageUrl(url),
          width: width,
          height: height,
          fit: b.string('fit') == 'contain' ? BoxFit.contain : BoxFit.cover,
          cacheWidth: _pixels(b, width),
          cacheHeight: width == null ? _pixels(b, height) : null,
          semanticLabel: b.string('label'),
          excludeFromSemantics: b.string('label') == null,
          errorBuilder: (_, __, ___) => blank,
        );
  if (b.flag('rounded')) image = ClipRRect(borderRadius: BorderRadius.circular(b.theme.radius), child: image);
  return b.has('tap') ? GestureDetector(onTap: b.on('tap'), child: image) : image;
}

Widget _avatar(UiBuild b) {
  final url = b.text('url'), size = b.size('size') ?? 40;
  final words = b.text('name').trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).take(2);
  return CircleAvatar(
    radius: size / 2,
    foregroundImage: url.isEmpty ? null : ResizeImage(NetworkImage(b.host.imageUrl(url)), width: _pixels(b, size)),
    // Without this a missing picture is an unhandled error; the letters are enough.
    onForegroundImageError: url.isEmpty ? null : (_, __) {},
    child: Text([for (final word in words) word.characters.first.toUpperCase()].join()),
  );
}

Widget _badge(UiBuild b) {
  final color = b.tone() ?? b.theme.tone(b.context, 'muted');
  final badge = DecoratedBox(
    decoration: BoxDecoration(color: color.withAlpha(31), borderRadius: BorderRadius.circular(999)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        b.text('text'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: b.theme.text(b.context, 'caption').copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    ),
  );
  // A column makes its pieces as wide as itself. A badge is as wide as its word.
  return Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, heightFactor: 1, child: badge);
}

/// Not Flutter's `ListTile`, which fails when what is behind the title is wide.
Widget _tile(UiBuild b) {
  final text = Theme.of(b.context).textTheme, muted = b.theme.tone(b.context, 'muted');
  final leading = b.slot('leading'), trailing = b.slot('trailing'), subtitle = b.text('subtitle');
  final tile = Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: FittedRow(
      children: [
        if (leading != null) Padding(padding: const EdgeInsetsDirectional.only(end: 16), child: leading),
        Grow(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.text('title'), style: text.bodyLarge),
              if (subtitle.isNotEmpty) Text(subtitle, style: text.bodyMedium?.copyWith(color: muted)),
            ],
          ),
        ),
        if (trailing != null) Padding(padding: const EdgeInsetsDirectional.only(start: 16), child: trailing),
      ],
    ),
  );
  return b.has('tap') ? InkWell(onTap: b.on('tap'), child: tile) : tile;
}

Widget _button(UiBuild b) {
  final loading = b.flag('loading'), icon = b.icon(), tone = b.tone();
  final onPressed = loading || b.flag('disabled') ? null : b.on('tap');
  final text = b.text('label'), isBare = text.isEmpty && (icon != null || loading);
  final label = FittedRow(
    children: [
      if (loading)
        const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
      else if (icon != null)
        Icon(icon, size: 18),
      if (!isBare && (loading || icon != null)) const SizedBox(width: 8),
      if (!isBare) Text(text, overflow: TextOverflow.ellipsis),
    ],
  );
  // With an icon alone it needs no more room than the icon and a finger.
  final padding = isBare ? const EdgeInsets.all(8) : null, least = isBare ? const Size.square(40) : null;
  return switch (b.string('kind')) {
    'text' => TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: tone, padding: padding, minimumSize: least),
      child: label,
    ),
    'outlined' => OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(foregroundColor: tone, padding: padding, minimumSize: least),
      child: label,
    ),
    'tonal' => FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(foregroundColor: tone, padding: padding, minimumSize: least),
      child: label,
    ),
    _ => FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(backgroundColor: tone, padding: padding, minimumSize: least),
      child: label,
    ),
  };
}

Widget _progress(UiBuild b) {
  final percent = b.number('percent');
  return LinearProgressIndicator(
    value: percent == null ? null : (percent / 100).clamp(0, 1),
    color: b.tone(),
    // Grey: in the theme's own pale colour an empty bar looks like a full one.
    backgroundColor: Theme.of(b.context).colorScheme.surfaceContainerHighest,
    minHeight: 6,
    borderRadius: BorderRadius.circular(3),
  );
}

Widget _scroll(UiBuild b) => Sideways(
  itemWidth: b.size('itemWidth'),
  children: [
    for (final (i, child) in b.children.indexed)
      Padding(
        padding: i == 0 ? EdgeInsets.zero : b.gapBefore(Axis.horizontal),
        // An `each` stands for its entries, and sees to them itself.
        child: b.node.children[i].type == 'each' ? child : SidewaysItem(child: child),
      ),
  ],
);
