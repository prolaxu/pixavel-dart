import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../config/app_config.dart';
import '../../utils/action_handler.dart';
import '../../utils/helpers.dart';
import '../../utils/huge_icon_resolver.dart';
import '../../utils/item_mapping.dart';
import '../dynamic_widget_builder.dart';
import 'dynamic_text.dart';

class DynamicCard extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final Map<String, dynamic>? itemData;

  const DynamicCard({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    final titleConfig = props['title'] as Map<String, dynamic>?;
    final subtitleConfig = props['subtitle'] as Map<String, dynamic>?;
    final imageUrl = _getStringValue(props['image']);
    final iconName = HugeIconResolver.nameFromProps(props['icon']);
    final onTapAction = props['onTap'] as Map<String, dynamic>?;
    final onRemoveAction = props['onRemoveAction'] as Map<String, dynamic>?;
    final onRemove =
        JsonHelpers.asBool(props['onRemove']) || onRemoveAction != null;
    final layout = props['layout'] as String? ?? 'list';
    final itemChildren = props['children'] as List<dynamic>?;

    return Card(
      elevation: config.theme.elevation.toDouble(),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
      ),
      child: InkWell(
        onTap: onTapAction != null
            ? () => ActionHandler.execute(
                  onTapAction,
                  context,
                  config,
                  parameters,
                  itemData: itemData,
                )
            : null,
        borderRadius:
            BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
        child: layout == 'grid'
            ? _buildGridContent(
                titleConfig,
                subtitleConfig,
                imageUrl,
                iconName,
                onRemove,
                onRemoveAction,
                itemChildren,
                context,
              )
            : _buildListContent(
                titleConfig,
                subtitleConfig,
                imageUrl,
                iconName,
                onRemove,
                onRemoveAction,
                itemChildren,
                context,
              ),
      ),
    );
  }

  Widget _buildGridContent(
    Map<String, dynamic>? titleConfig,
    Map<String, dynamic>? subtitleConfig,
    String? imageUrl,
    String? iconName,
    bool onRemove,
    Map<String, dynamic>? onRemoveAction,
    List<dynamic>? itemChildren,
    BuildContext context,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildGridImage(imageUrl, iconName, context),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (titleConfig != null)
                _buildTitleText(titleConfig, maxLines: 2),
              if (subtitleConfig != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _buildSubtitleText(
                    subtitleConfig,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (itemChildren != null && itemChildren.isNotEmpty)
          _buildItemChildren(itemChildren, context),
      ],
    );
  }

  Widget _buildGridImage(String? imageUrl, String? iconName, BuildContext context) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return AspectRatio(
        aspectRatio: 1,
        child: CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          placeholder: (context, url) => Container(color: Colors.grey[200]),
          errorWidget: (context, url, error) => Container(
            color: Colors.grey[100],
            child: Icon(Icons.image_not_supported, color: Colors.grey[400]),
          ),
        ),
      );
    }

    if (iconName != null) {
      return Container(
        color: Colors.grey[100],
        child: Center(
          child: HugeIconResolver.build(context, iconName, size: 32),
        ),
      );
    }

    return Container(color: Colors.grey[100]);
  }

  Widget _buildListContent(
    Map<String, dynamic>? titleConfig,
    Map<String, dynamic>? subtitleConfig,
    String? imageUrl,
    String? iconName,
    bool onRemove,
    Map<String, dynamic>? onRemoveAction,
    List<dynamic>? itemChildren,
    BuildContext context,
  ) {
    final hasImage = (imageUrl != null && imageUrl.isNotEmpty) || iconName != null;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasImage) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: imageUrl != null && imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (context, url) =>
                                Container(color: Colors.grey[200]),
                            errorWidget: (context, url, error) => Container(
                              color: Colors.grey[100],
                              child: Icon(Icons.image_not_supported,
                                  color: Colors.grey[400], size: 28),
                            ),
                          )
                        : Container(
                            color: Colors.grey[100],
                            child: Center(
                              child: HugeIconResolver.build(context, iconName!, size: 28),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (titleConfig != null)
                      _buildTitleText(titleConfig, maxLines: 2),
                    if (subtitleConfig != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _buildSubtitleText(
                          subtitleConfig,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (onRemove) ...[
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onRemoveAction == null
                      ? null
                      : () => ActionHandler.execute(
                            onRemoveAction,
                            context,
                            config,
                            parameters,
                            itemData: itemData,
                          ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(Icons.close,
                        size: 18, color: Colors.grey[400]),
                  ),
                ),
              ],
            ],
          ),
          if (itemChildren != null && itemChildren.isNotEmpty)
            _buildItemChildren(itemChildren, context),
        ],
      ),
    );
  }

  Widget _buildItemChildren(List<dynamic> children, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: children.map((child) {
          return DynamicWidgetBuilder.build(
            child as Map<String, dynamic>,
            context,
            config,
            parameters,
            itemData: itemData,
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTitleText(
    Map<String, dynamic> config, {
    int? maxLines,
  }) {
    final text = config['text'] as String;
    final style = _parseTextStyle(config['style']);
    if (text.contains('{{')) {
      return DynamicText(
        template: text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines != null ? TextOverflow.ellipsis : null,
      );
    }
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : null,
    );
  }

  Widget _buildSubtitleText(
    Map<String, dynamic> config, {
    int? maxLines,
    TextStyle? style,
  }) {
    final text = config['text'] as String;
    final resolvedStyle = style ?? _parseTextStyle(config['style']);
    if (text.contains('{{')) {
      return DynamicText(
        template: text,
        style: resolvedStyle,
        maxLines: maxLines,
        overflow: maxLines != null ? TextOverflow.ellipsis : null,
      );
    }
    return Text(
      text,
      style: resolvedStyle,
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : null,
    );
  }

  String? _getStringValue(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      if (value.contains('{{') && itemData != null) {
        return ItemMapping.resolveValue(itemData!, value);
      }
      return value;
    }
    if (value is Map && value.containsKey('text')) return value['text'];
    return null;
  }

  TextStyle? _parseTextStyle(dynamic styleConfig) {
    if (styleConfig == null) return null;
    return TextStyle(
      fontSize: JsonHelpers.asDoubleOr(styleConfig['size'], 14),
      fontWeight: styleConfig['weight'] == 'bold'
          ? FontWeight.bold
          : FontWeight.normal,
      color: styleConfig['color'] != null
          ? Color(
              int.parse(styleConfig['color'].replaceFirst('#', '0xff')),
            )
          : null,
    );
  }
}
