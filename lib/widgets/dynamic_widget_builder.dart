import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../utils/helpers.dart';
import 'components/remote_detail.dart';
import 'components/auth_guard.dart';
import 'components/when_widget.dart';
import 'components/dynamic_icon.dart';
import 'components/dynamic_button.dart';
import 'components/dynamic_card.dart';
import 'components/remote_list.dart';
import 'components/store_list.dart';
import 'components/search_bar.dart';
import 'components/section_header.dart';
import 'components/carousel.dart';
import 'components/dropdown.dart';
import 'components/text_input.dart';
import 'components/badge.dart';
import 'components/dynamic_text.dart';
import 'components/clickable.dart';
import 'components/image.dart';
import 'components/card.dart';
import 'components/loader.dart';
import 'components/error_view.dart';
import 'components/empty_state.dart';
import 'components/modal.dart';
import 'components/bottom_sheet.dart';
import 'components/switch_widget.dart';
import 'components/infinite_scroll_list.dart';
import 'components/dynamic_form.dart';
import 'components/grid_view.dart';
import 'components/dynamic_table.dart';

class DynamicWidgetBuilder {
  static Widget build(
    Map<String, dynamic> node,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) {
    final type = node['type'] as String;
    final props = node['props'] as Map<String, dynamic>? ?? {};
    final children = node['children'] as List? ?? [];

    switch (type) {
      case 'Scaffold':
        return _buildScaffold(
          props,
          children,
          context,
          config,
          parameters,
          itemData: itemData,
        );
      case 'Column':
        return _buildColumn(
          props,
          children,
          context,
          config,
          parameters,
          itemData: itemData,
        );
      case 'Row':
        return _buildRow(
          props,
          children,
          context,
          config,
          parameters,
          itemData: itemData,
        );
      case 'Padding':
        return _buildPadding(
          props,
          children,
          context,
          config,
          parameters,
          itemData: itemData,
        );
      case 'Text':
        return _buildText(props);
      case 'Icon':
        return DynamicIcon(props: props);
      case 'DynamicButton':
        return DynamicButton(
          props: props,
          config: config,
          parameters: parameters,
        );
      case 'DynamicCard':
        return DynamicCard(
          props: props,
          config: config,
          parameters: parameters,
          itemData: itemData,
        );
      case 'RemoteList':
        return RemoteList(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'RemoteDetail':
        return RemoteDetail(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'When':
        return WhenWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'AuthGuard':
        return AuthGuardWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'StoreList':
        return StoreList(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'SearchBar':
        return SearchBarWidget(
          props: props,
          config: config,
          parameters: parameters,
        );
      case 'SectionHeader':
        return SectionHeader(
          props: props,
          config: config,
          parameters: parameters,
        );
      case 'Carousel':
        return CarouselWidget(props: props);
      case 'Dropdown':
        return DropdownWidget(
          props: props,
          config: config,
          parameters: parameters,
        );
      case 'TextInput':
        return TextInputWidget(
          props: props,
          config: config,
          parameters: parameters,
        );
      case 'Badge':
        return BadgeWidget(props: props);
      case 'Clickable':
        return ClickableWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
          itemData: itemData,
        );
      case 'Image':
        return ImageWidget(props: props);
      case 'Card':
        return CardWidget(
          props: props,
          config: config,
          children: children,
          itemData: itemData,
        );
      case 'Loader':
        return LoaderWidget(props: props);
      case 'ErrorView':
        return ErrorViewWidget(props: props);
      case 'EmptyState':
        return EmptyStateWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'Modal':
        return ModalWidget(
          config: config,
          parameters: parameters,
          children: children,
          itemData: itemData,
        );
      case 'BottomSheet':
        return BottomSheetWidget(
          config: config,
          parameters: parameters,
          children: children,
          itemData: itemData,
        );
      case 'Switch':
        return SwitchWidget(props: props);
      case 'InfiniteScrollList':
        return InfiniteScrollListWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
        );
      case 'DynamicForm':
        return DynamicFormWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
          itemData: itemData,
        );
      case 'GridView':
        return GridViewWidget(
          props: props,
          config: config,
          parameters: parameters,
          children: children,
          itemData: itemData,
        );
      case 'DynamicTable':
        return DynamicTableWidget(props: props);
      case 'Spacer':
        return _buildSpacer(props);
      default:
        return _buildUnknownWidget(type, props);
    }
  }

  static Widget _buildUnknownWidget(String type, Map<String, dynamic> props) {
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.orange.shade700, size: 16),
              const SizedBox(width: 6),
              Text(
                'Unknown widget: $type',
                style: TextStyle(
                  color: Colors.orange.shade800,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (props.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'props: ${props.keys.join(', ')}',
              style: TextStyle(
                color: Colors.orange.shade600,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Widget _buildScaffold(
    Map<String, dynamic> props,
    List children,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) {
    final title = props['title'] as String?;
    final showAppBar = JsonHelpers.asBool(props['showAppBar'], fallback: true);
    final showBackButton = JsonHelpers.asBool(props['showBackButton']);

    return Scaffold(
      appBar: showAppBar
          ? AppBar(
              title: Text(title ?? ''),
              leading: showBackButton
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(config.initialRoute);
                        }
                      },
                    )
                  : null,
            )
          : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children.map((child) {
            return DynamicWidgetBuilder.build(
              child,
              context,
              config,
              parameters,
              itemData: itemData,
            );
          }).toList(),
        ),
      ),
    );
  }

  static Widget _buildColumn(
    Map<String, dynamic> props,
    List children,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) {
    final mainAxisAlignment =
        _parseMainAxisAlignment(props['mainAxisAlignment']);
    final crossAxisAlignment =
        _parseCrossAxisAlignment(props['crossAxisAlignment']);
    final paddingMap = props['padding'] as Map<String, dynamic>?;
    EdgeInsets padding = EdgeInsets.zero;
    if (paddingMap != null) {
      padding = EdgeInsets.fromLTRB(
        JsonHelpers.asDoubleOr(paddingMap['left'], 0),
        JsonHelpers.asDoubleOr(paddingMap['top'], 0),
        JsonHelpers.asDoubleOr(paddingMap['right'], 0),
        JsonHelpers.asDoubleOr(paddingMap['bottom'], 0),
      );
    }
    return Padding(
      padding: padding,
      child: Column(
        mainAxisAlignment: mainAxisAlignment,
        crossAxisAlignment: crossAxisAlignment,
        children: children
            .map(
              (c) => DynamicWidgetBuilder.build(
                c,
                context,
                config,
                parameters,
                itemData: itemData,
              ),
            )
            .toList(),
      ),
    );
  }

  static Widget _buildRow(
    Map<String, dynamic> props,
    List children,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) {
    final mainAxisAlignment =
        _parseMainAxisAlignment(props['mainAxisAlignment']);
    final crossAxisAlignment =
        _parseCrossAxisAlignment(props['crossAxisAlignment']);
    final scroll = JsonHelpers.asBool(props['scroll']);
    final expandChildren = JsonHelpers.asBool(props['expandChildren']);

    Widget rowWidget = Row(
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      children: expandChildren
          ? children.map((child) {
              final childNode = child as Map<String, dynamic>;
              final childType = childNode['type'] as String?;
              final widget = DynamicWidgetBuilder.build(
                childNode,
                context,
                config,
                parameters,
                itemData: itemData,
              );
              if (childType == 'Spacer') {
                return widget;
              }
              return Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: widget,
                ),
              );
            }).toList()
          : children
              .map(
                (c) => DynamicWidgetBuilder.build(
                  c,
                  context,
                  config,
                  parameters,
                  itemData: itemData,
                ),
              )
              .toList(),
    );

    if (scroll) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: rowWidget,
      );
    }
    return rowWidget;
  }

  static Widget _buildPadding(
    Map<String, dynamic> props,
    List children,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) {
    final paddingMap = props['padding'] as Map<String, dynamic>?;
    EdgeInsets padding = EdgeInsets.zero;
    if (paddingMap != null) {
      padding = EdgeInsets.fromLTRB(
        JsonHelpers.asDoubleOr(paddingMap['left'], 0),
        JsonHelpers.asDoubleOr(paddingMap['top'], 0),
        JsonHelpers.asDoubleOr(paddingMap['right'], 0),
        JsonHelpers.asDoubleOr(paddingMap['bottom'], 0),
      );
    }
    return Padding(
      padding: padding,
      child: children.isNotEmpty
          ? DynamicWidgetBuilder.build(
              children.first,
              context,
              config,
              parameters,
              itemData: itemData,
            )
          : const SizedBox.shrink(),
    );
  }

  static Widget _buildText(Map<String, dynamic> props) {
    final textConfig = props['text'];
    final styleConfig = props['style'] as Map<String, dynamic>?;

    String text = '';
    if (textConfig is String) {
      text = textConfig;
    } else if (textConfig is Map && textConfig.containsKey('text')) {
      text = textConfig['text'];
    }

    if (text.contains('{{')) {
      TextStyle? style;
      if (styleConfig != null) {
        style = TextStyle(
          fontSize: JsonHelpers.asDoubleOr(styleConfig['size'], 14),
          fontWeight: _parseFontWeight(styleConfig['weight']),
          color: _parseColor(styleConfig['color']),
        );
      }
      return DynamicText(template: text, style: style);
    }

    TextStyle? style;
    if (styleConfig != null) {
      style = TextStyle(
        fontSize: JsonHelpers.asDoubleOr(styleConfig['size'], 14),
        fontWeight: _parseFontWeight(styleConfig['weight']),
        color: _parseColor(styleConfig['color']),
      );
    }

    return Text(text, style: style);
  }

  static Widget _buildSpacer(Map<String, dynamic> props) {
    final width = JsonHelpers.asDouble(props['width']);
    final height = JsonHelpers.asDouble(props['height']);
    if (width != null) return SizedBox(width: width);
    if (height != null) return SizedBox(height: height);
    return const SizedBox.shrink();
  }

  static MainAxisAlignment _parseMainAxisAlignment(String? value) {
    switch (value) {
      case 'start':
        return MainAxisAlignment.start;
      case 'end':
        return MainAxisAlignment.end;
      case 'center':
        return MainAxisAlignment.center;
      case 'spaceBetween':
        return MainAxisAlignment.spaceBetween;
      case 'spaceAround':
        return MainAxisAlignment.spaceAround;
      case 'spaceEvenly':
        return MainAxisAlignment.spaceEvenly;
      default:
        return MainAxisAlignment.start;
    }
  }

  static CrossAxisAlignment _parseCrossAxisAlignment(String? value) {
    switch (value) {
      case 'start':
        return CrossAxisAlignment.start;
      case 'end':
        return CrossAxisAlignment.end;
      case 'center':
        return CrossAxisAlignment.center;
      case 'stretch':
        return CrossAxisAlignment.stretch;
      default:
        return CrossAxisAlignment.start;
    }
  }

  static FontWeight _parseFontWeight(String? value) {
    switch (value?.toLowerCase()) {
      case 'bold':
        return FontWeight.bold;
      case 'normal':
        return FontWeight.normal;
      case 'w100':
        return FontWeight.w100;
      case 'w200':
        return FontWeight.w200;
      case 'w300':
        return FontWeight.w300;
      case 'w400':
        return FontWeight.w400;
      case 'w500':
        return FontWeight.w500;
      case 'w600':
        return FontWeight.w600;
      case 'w700':
        return FontWeight.w700;
      case 'w800':
        return FontWeight.w800;
      case 'w900':
        return FontWeight.w900;
      default:
        return FontWeight.normal;
    }
  }

  static Color _parseColor(String? hex) {
    if (hex == null) return Colors.black;
    return Color(int.parse(hex.replaceFirst('#', '0xff')));
  }
}
