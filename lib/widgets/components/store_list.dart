import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/store_manager.dart';
import '../../utils/item_mapping.dart';
import '../dynamic_widget_builder.dart';

class StoreList extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const StoreList({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) {
    final storeKey = props['storeKey'] as String;
    final itemMapping = props['itemMapping'] as Map<String, dynamic>;
    final itemType = props['itemType'] as String? ?? 'DynamicCard';
    final emptyMessage =
        props['emptyMessage'] as String? ?? 'No items found.';

    return Consumer<StoreManager>(
      builder: (context, storeManager, child) {
        final store = storeManager.getStore(storeKey);
        final items = store?.state['items'] as List? ?? [];

        if (items.isEmpty) {
          return Center(child: Text(emptyMessage));
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = Map<String, dynamic>.from(items[index] as Map);
            final mappedItem = ItemMapping.mapItem(item, itemMapping);
            final removeMapping = itemMapping['onRemove'];
            final cardProps = <String, dynamic>{
              'title': {'text': mappedItem['title'] ?? ''},
              'subtitle': {'text': mappedItem['subtitle'] ?? ''},
              'image': mappedItem['image'],
              'onTap': {
                'type': 'navigate',
                'route': mappedItem['route'] ?? '',
              },
            };

            if (removeMapping != null) {
              cardProps['onRemove'] = true;
              cardProps['onRemoveAction'] = {
                'type': 'removeFromCart',
                'store': storeKey,
              };
            }

            if (children.isNotEmpty) {
              cardProps['children'] = children;
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DynamicWidgetBuilder.build(
                {
                  'type': itemType,
                  'props': cardProps,
                },
                context,
                config,
                parameters,
                itemData: item,
              ),
            );
          },
        );
      },
    );
  }
}
