import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../utils/route_utils.dart';
import 'route_store_hydrator.dart';
import 'dynamic_widget_builder.dart';
import 'scaffold_with_bottom_nav.dart';

class DynamicScreen extends StatelessWidget {
  final AppConfig config;
  final String routePath;
  final Map<String, String> parameters;

  const DynamicScreen({
    super.key,
    required this.config,
    required this.routePath,
    required this.parameters,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedPath = RouteUtils.pathOnly(routePath);
    final routeConfig = config.getRoute(normalizedPath);
    if (routeConfig == null) {
      return const Scaffold(body: Center(child: Text('Route not found')));
    }

    final screenJson = routeConfig['screen'] as Map<String, dynamic>;
    final bottomNav = screenJson['props']['bottomNav'] as List?;

    if (bottomNav != null) {
      return RouteStoreHydrator(
        parameters: parameters,
        child: ScaffoldWithBottomNav(
          config: config,
          routePath: normalizedPath,
          parameters: parameters,
          bottomNavItems: bottomNav,
        ),
      );
    }

    return RouteStoreHydrator(
      parameters: parameters,
      child: DynamicWidgetBuilder.build(
        screenJson,
        context,
        config,
        parameters,
      ),
    );
  }
}
