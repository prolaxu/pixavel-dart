import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../providers/item_data_scope.dart';
import '../../utils/item_mapping.dart';

class ImageWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const ImageWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    var url = props['url'] as String? ?? '';
    final item = ItemDataScope.maybeOf(context);

    if (url.contains('{{') && item != null) {
      url = ItemMapping.resolveValue(item, url);
    }

    final w = _parseDimension(props['width']);
    final h = _parseDimension(props['height']);

    if (url.isEmpty) {
      return SizedBox(width: w ?? double.infinity, height: h);
    }

    final hasExplicitHeight = h != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: CachedNetworkImage(
        imageUrl: url,
        width: w ?? double.infinity,
        height: h,
        fit: hasExplicitHeight ? BoxFit.cover : BoxFit.fitWidth,
        placeholder: (context, url) => Container(color: Colors.grey[200]),
        errorWidget: (context, url, error) => Container(
          color: Colors.grey[100],
          child: const Icon(Icons.image_not_supported, color: Colors.grey),
        ),
      ),
    );
  }

  double? _parseDimension(dynamic value) {
    if (value is num) return value.toDouble();
    return null;
  }
}
