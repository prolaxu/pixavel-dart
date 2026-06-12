import '../providers/store_manager.dart';
import '../utils/expression_resolver.dart';

/// Executes store-related actions defined in JSON.
class StoreActionExecutor {
  static void execute(
    Map<String, dynamic> action,
    StoreManager storeManager, {
    Map<String, String> parameters = const {},
    Map<String, dynamic>? itemData,
  }) {
    final type = action['type'] as String;
    final storeName = action['store'] as String?;

    switch (type) {
      case 'setStoreValue':
      case 'updateState':
        if (storeName == null) return;
        final field = (action['field'] ?? action['key']) as String;
        dynamic value = action['value'];
        value = ExpressionResolver.resolveValue(
          value,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        storeManager.setValue(storeName, field, value);
        break;

      case 'increment':
        if (storeName == null) return;
        storeManager.increment(
          storeName,
          action['field'] as String,
          amount: action['amount'] as int? ?? 1,
        );
        break;

      case 'decrement':
        if (storeName == null) return;
        storeManager.decrement(
          storeName,
          action['field'] as String,
          amount: action['amount'] as int? ?? 1,
        );
        break;

      case 'clearStore':
        if (storeName == null) return;
        storeManager.resetStore(storeName);
        break;

      case 'addToCart':
        _addToList(
          action: action,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        break;

      case 'removeFromCart':
        _removeFromList(
          action: action,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        break;

      case 'updateCartQuantity':
        _updateListQuantity(
          action: action,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        break;
    }
  }

  static void _addToList({
    required Map<String, dynamic> action,
    required StoreManager storeManager,
    required Map<String, String> parameters,
    Map<String, dynamic>? itemData,
  }) {
    final storeName = action['store'] as String;
    final listField = action['listField'] as String? ?? 'items';
    final matchKey = action['matchKey'] as String? ?? 'product_id';
    final item = ExpressionResolver.resolveMap(
      Map<String, dynamic>.from(action['item'] as Map),
      storeManager: storeManager,
      parameters: parameters,
      itemData: itemData,
    );

    final items = storeManager
        .listValue(storeName, listField)
        .map((entry) => Map<String, dynamic>.from(entry as Map))
        .toList();

    final matchValue = item[matchKey]?.toString();
    if (matchValue == null || matchValue.isEmpty) {
      return;
    }
    item[matchKey] = matchValue;
    final price = _parseNumber(item['price']);
    if (price != null) {
      item['price'] = price;
    }

    final existingIndex = items.indexWhere(
      (entry) => entry[matchKey]?.toString() == matchValue,
    );

    if (existingIndex != -1) {
      final quantityKey = action['quantityField'] as String? ?? 'quantity';
      final currentQty = items[existingIndex][quantityKey];
      final addQty = item[quantityKey] ?? 1;
      items[existingIndex][quantityKey] =
          (currentQty is num ? currentQty.toInt() : 0) +
          (addQty is num ? addQty.toInt() : 1);
      item.forEach((key, value) {
        if (key == matchKey || key == quantityKey) return;
        items[existingIndex][key] = value;
      });
    } else {
      items.add(item);
    }

    storeManager.setList(storeName, listField, items);
  }

  static double? _parseNumber(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[^\d.-]'), '');
      return double.tryParse(cleaned);
    }
    return null;
  }

  static void _removeFromList({
    required Map<String, dynamic> action,
    required StoreManager storeManager,
    required Map<String, String> parameters,
    Map<String, dynamic>? itemData,
  }) {
    final storeName = action['store'] as String;
    final listField = action['listField'] as String? ?? 'items';
    final items = storeManager
        .listValue(storeName, listField)
        .map((entry) => Map<String, dynamic>.from(entry as Map))
        .toList();

    if (action.containsKey('index')) {
      final index = ExpressionResolver.resolveValue(
        action['index'],
        storeManager: storeManager,
        parameters: parameters,
        itemData: itemData,
      );
      if (index is int && index >= 0 && index < items.length) {
        items.removeAt(index);
      }
    } else if (action.containsKey('product_id')) {
      final productId = ExpressionResolver.resolveValue(
        action['product_id'],
        storeManager: storeManager,
        parameters: parameters,
        itemData: itemData,
      ).toString();
      items.removeWhere((entry) => entry['product_id']?.toString() == productId);
    } else if (itemData != null) {
      final matchKey = action['matchKey'] as String? ?? 'product_id';
      final matchValue = itemData[matchKey]?.toString();
      items.removeWhere(
        (entry) => entry[matchKey]?.toString() == matchValue,
      );
    }

    storeManager.setList(storeName, listField, items);
  }

  static void _updateListQuantity({
    required Map<String, dynamic> action,
    required StoreManager storeManager,
    required Map<String, String> parameters,
    Map<String, dynamic>? itemData,
  }) {
    final storeName = action['store'] as String;
    final listField = action['listField'] as String? ?? 'items';
    final quantityField = action['quantityField'] as String? ?? 'quantity';
    final quantity = ExpressionResolver.resolveValue(
      action['quantity'],
      storeManager: storeManager,
      parameters: parameters,
      itemData: itemData,
    );

    if (quantity is! num) return;

    final items = storeManager
        .listValue(storeName, listField)
        .map((entry) => Map<String, dynamic>.from(entry as Map))
        .toList();

    final index = ExpressionResolver.resolveValue(
      action['index'],
      storeManager: storeManager,
      parameters: parameters,
      itemData: itemData,
    );

    if (index is int && index >= 0 && index < items.length) {
      if (quantity <= 0) {
        items.removeAt(index);
      } else {
        items[index][quantityField] = quantity.toInt();
      }
      storeManager.setList(storeName, listField, items);
    }
  }
}
