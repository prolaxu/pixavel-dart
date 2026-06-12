import 'package:flutter/material.dart';
import '../../utils/helpers.dart';
import '../../utils/huge_icon_resolver.dart';

class DynamicIcon extends StatelessWidget {
  final Map<String, dynamic> props;

  const DynamicIcon({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    final name = props['name'] as String?;
    final size = JsonHelpers.asDoubleOr(props['size'], 24);

    return HugeIconResolver.build(context, name, size: size);
  }
}
