import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Resolves Hugeicons icon names from JSON (e.g. "Home01") to icon data.
class HugeIconResolver {
  static const Map<String, List<List<dynamic>>> _icons = {
    // Bottom navigation
    'Home01': HugeIcons.strokeRoundedHome01,
    'Search01': HugeIcons.strokeRoundedSearch01,
    'ShoppingCart01': HugeIcons.strokeRoundedShoppingCart01,
    'Favourite': HugeIcons.strokeRoundedFavourite,
    'UserCircle': HugeIcons.strokeRoundedUserCircle,
    // Categories
    'Computer': HugeIcons.strokeRoundedComputer,
    'Dress01': HugeIcons.strokeRoundedDress01,
    'Football': HugeIcons.strokeRoundedFootball,
    'Book01': HugeIcons.strokeRoundedBook01,
    'Mirror': HugeIcons.strokeRoundedMirror,
    'ToyTrain': HugeIcons.strokeRoundedToyTrain,
    'Medicine01': HugeIcons.strokeRoundedMedicine01,
    // Profile menu
    'ShoppingBag01': HugeIcons.strokeRoundedShoppingBag01,
    'Location01': HugeIcons.strokeRoundedLocation01,
    'CreditCard': HugeIcons.strokeRoundedCreditCard,
    'Notification01': HugeIcons.strokeRoundedNotification01,
    'HelpCircle': HugeIcons.strokeRoundedHelpCircle,
    'InformationCircle': HugeIcons.strokeRoundedInformationCircle,
    'Package01': HugeIcons.strokeRoundedPackage01,
  };

  static List<List<dynamic>>? resolve(String? name) {
    if (name == null || name.isEmpty) return null;
    return _icons[name];
  }

  static String? nameFromProps(dynamic icon) {
    if (icon is Map) return icon['name'] as String?;
    if (icon is String) return icon;
    return null;
  }

  static Widget build(
    BuildContext context,
    String? name, {
    double size = 24,
    Color? color,
  }) {
    final icon = resolve(name);
    if (icon == null) {
      return Icon(Icons.help_outline, size: size, color: color);
    }

    return HugeIcon(
      icon: icon,
      size: size,
      color: color,
    );
  }

  static Widget buildFromProps(
    BuildContext context,
    dynamic iconProps, {
    double size = 24,
    Color? color,
  }) {
    return build(context, nameFromProps(iconProps), size: size, color: color);
  }
}
