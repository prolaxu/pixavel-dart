import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../providers/store_manager.dart';
import '../utils/route_utils.dart';
import '../widgets/dynamic_screen.dart';

GoRouter createAppRouter(AppConfig config, StoreManager storeManager) {
  return GoRouter(
    initialLocation: config.initialRoute,
    refreshListenable: storeManager,
    redirect: (context, state) {
      final path = RouteUtils.pathOnly(state.uri.path);
      final routeConfig = config.getRoute(path);
      if (routeConfig?['requiresAuth'] == true) {
        final isLoggedIn =
            storeManager.getStore('user')?.state['isLoggedIn'] == true;
        if (!isLoggedIn) {
          final redirectTo = Uri.encodeComponent(state.uri.toString());
          return '/login?redirect=$redirectTo';
        }
      }
      return null;
    },
    routes: [
      for (final route in config.routes)
        GoRoute(
          path: route['path'] as String,
          builder: (context, state) {
            final parameters = <String, String>{
              ...state.pathParameters,
              ...state.uri.queryParameters,
            };

            return DynamicScreen(
              config: config,
              routePath: state.uri.path,
              parameters: parameters,
            );
          },
        ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Not Found')),
      body: Center(
        child: Text('Route not found: ${state.uri}'),
      ),
    ),
  );
}
