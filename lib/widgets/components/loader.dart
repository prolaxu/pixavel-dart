import 'package:flutter/material.dart';

class LoaderWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const LoaderWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}
