import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/item_data_scope.dart';

class CarouselWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const CarouselWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    final images = _resolveImages(context);

    if (images.isEmpty) {
      return const SizedBox.shrink();
    }

    return CarouselSlider(
      options: CarouselOptions(
        height: 300,
        autoPlay: images.length > 1,
        enlargeCenterPage: true,
        viewportFraction: 0.9,
      ),
      items: images.map((imageUrl) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            width: double.infinity,
            fit: BoxFit.cover,
            placeholder: (context, url) =>
                Container(color: Colors.grey[200]),
            errorWidget: (context, url, error) =>
                Icon(Icons.error, color: Colors.grey[400]),
          ),
        );
      }).toList(),
    );
  }

  List<String> _resolveImages(BuildContext context) {
    final useItemImages = props['useItemImages'] == true;
    final images = props['images'];

    if (images is List && images.isNotEmpty && !useItemImages) {
      return images.map((image) => image.toString()).toList();
    }

    final item = ItemDataScope.maybeOf(context);
    if (item == null) {
      if (images is List) {
        return images.map((image) => image.toString()).toList();
      }
      return [];
    }

    final itemImages = item['images'];
    if (itemImages is List && itemImages.isNotEmpty) {
      return itemImages.map((image) => image.toString()).toList();
    }

    final image = item['image'];
    if (image != null && image.toString().isNotEmpty) {
      return [image.toString()];
    }

    return [];
  }
}
