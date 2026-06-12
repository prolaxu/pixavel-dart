import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../utils/route_utils.dart';

class AppConfig {
  final String version;
  final Environment environment;
  final Capabilities capabilities;
  final Broadcasting broadcasting;
  final ThemeConfig theme;
  final RouterConfig router;

  AppConfig({
    required this.version,
    required this.environment,
    required this.capabilities,
    required this.broadcasting,
    required this.theme,
    required this.router,
  });

  String get initialRoute => router.initialRoute;

  List<Map<String, dynamic>> get routes => router.routes;

  Map<String, dynamic>? getRoute(String path) {
    return matchRoute(path)?.routeConfig;
  }

  RouteMatch? matchRoute(String? fullRoute, [Map<String, String>? arguments]) {
    if (fullRoute == null || fullRoute.isEmpty) return null;

    final path = RouteUtils.pathOnly(fullRoute);

    for (final route in routes) {
      final pattern = route['path'] as String;
      if (RouteUtils.matchesPath(pattern, path)) {
        final parameters = RouteUtils.extractParams(pattern, path);
        parameters.addAll(RouteUtils.parseQueryParameters(fullRoute));
        if (arguments != null) {
          parameters.addAll(arguments);
        }

        return RouteMatch(
          routeConfig: route,
          path: path,
          parameters: parameters,
        );
      }
    }

    return null;
  }

  Map<String, String> getRouteParameters(
    String fullRoute, [
    Map<String, String>? arguments,
  ]) {
    return matchRoute(fullRoute, arguments)?.parameters ?? {};
  }

  Map<String, dynamic> getAllStores() {
    final stores = <String, dynamic>{};
    for (var route in router.routes) {
      if (route.containsKey('stores')) {
        final routeStores = route['stores'] as Map<String, dynamic>;
        routeStores.forEach((key, value) {
          if (!stores.containsKey(key)) {
            stores[key] = value;
          }
        });
      }
    }
    return stores;
  }

  Map<String, String> extractParams(String pattern, String path) {
    return RouteUtils.extractParams(pattern, path);
  }

  static Future<AppConfig> loadFromAsset(String path) async {
    final jsonString = await rootBundle.loadString(path);
    return loadFromJson(jsonString);
  }

  static Future<AppConfig> loadFromUrl(String url) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load app config from $url (${response.statusCode})',
      );
    }
    return loadFromJson(response.body);
  }

  static AppConfig loadFromJson(String jsonString) {
    final json = jsonDecode(jsonString) as Map<String, dynamic>;
    return AppConfig(
      version: json['version'],
      environment: Environment.fromJson(json['environment']),
      capabilities: Capabilities.fromJson(json['capabilities']),
      broadcasting: Broadcasting.fromJson(json['broadcasting']),
      theme: ThemeConfig.fromJson(json['theme']),
      router: RouterConfig.fromJson(json['router']),
    );
  }
}

class Environment {
  final String name;
  final String apiBaseUrl;
  final bool showDebugBanner;
  final String guestRedirectRoute;

  Environment({
    required this.name,
    required this.apiBaseUrl,
    required this.showDebugBanner,
    this.guestRedirectRoute = '/login',
  });

  factory Environment.fromJson(Map<String, dynamic> json) => Environment(
        name: json['name'],
        apiBaseUrl: json['apiBaseUrl'],
        showDebugBanner: json['showDebugBanner'],
        guestRedirectRoute: json['guestRedirectRoute'] as String? ?? '/login',
      );

  Environment withApiBaseUrl(String url) => Environment(
        name: name,
        apiBaseUrl: url,
        showDebugBanner: showDebugBanner,
      );

  /// Joins [path] with [apiBaseUrl]. Paths may be absolute URLs, server-root
  /// paths (`/api/search`), or paths relative to the API base (`/search`).
  String resolveApiUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }

    final base = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;

    var relative = path.startsWith('/') ? path : '/$path';

    if (base.endsWith('/api') && relative.startsWith('/api/')) {
      relative = relative.substring(4);
    } else if (base.endsWith('/api') && relative == '/api') {
      relative = '';
    }

    return '$base$relative';
  }
}

class Capabilities {
  final List<String> native;

  Capabilities({required this.native});

  factory Capabilities.fromJson(Map<String, dynamic> json) => Capabilities(
        native: List<String>.from(json['native']),
      );
}

class Broadcasting {
  final bool enabled;

  Broadcasting({required this.enabled});

  factory Broadcasting.fromJson(Map<String, dynamic> json) => Broadcasting(
        enabled: json['enabled'],
      );
}

class ThemeConfig {
  final Map<String, String> colors;
  final Map<String, String> typography;
  final Map<String, double> shape;
  final Map<String, double> spacing;
  final int elevation;

  ThemeConfig({
    required this.colors,
    required this.typography,
    required this.shape,
    required this.spacing,
    required this.elevation,
  });

  factory ThemeConfig.fromJson(Map<String, dynamic> json) => ThemeConfig(
        colors: Map<String, String>.from(json['colors']),
        typography: Map<String, String>.from(json['typography']),
        shape: Map<String, double>.from(
          (json['shape'] as Map).map(
            (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
          ),
        ),
        spacing: Map<String, double>.from(
          (json['spacing'] as Map).map(
            (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
          ),
        ),
        elevation: json['elevation'],
      );
}

class RouterConfig {
  final String initialRoute;
  final List<Map<String, dynamic>> routes;

  RouterConfig({required this.initialRoute, required this.routes});

  factory RouterConfig.fromJson(Map<String, dynamic> json) => RouterConfig(
        initialRoute: json['initialRoute'],
        routes: List<Map<String, dynamic>>.from(json['routes']),
      );
}
