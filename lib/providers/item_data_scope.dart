import 'package:flutter/material.dart';

/// Provides fetched record data (e.g. a product) to descendant widgets.
class ItemDataScope extends InheritedWidget {
  final Map<String, dynamic> item;

  const ItemDataScope({
    super.key,
    required this.item,
    required super.child,
  });

  static Map<String, dynamic>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ItemDataScope>()
        ?.item;
  }

  @override
  bool updateShouldNotify(ItemDataScope oldWidget) {
    return oldWidget.item != item;
  }
}
