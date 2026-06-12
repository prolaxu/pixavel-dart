/// Utilities for parsing and matching app routes from JSON config.
class RouteUtils {
  static String pathOnly(String route) {
    if (route.isEmpty) return '/';

    final uri = Uri.parse(route.startsWith('/') ? route : '/$route');
    var path = uri.path;

    if (path.isEmpty) return '/';
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    return path;
  }

  static List<String> splitPath(String path) {
    return pathOnly(path).split('/').where((part) => part.isNotEmpty).toList();
  }

  static bool matchesPath(String pattern, String path) {
    final patternParts = splitPath(pattern);
    final pathParts = splitPath(path);

    if (patternParts.length != pathParts.length) return false;

    for (int i = 0; i < patternParts.length; i++) {
      if (patternParts[i].startsWith(':')) continue;
      if (patternParts[i] != pathParts[i]) return false;
    }

    return true;
  }

  static Map<String, String> extractParams(String pattern, String path) {
    final params = <String, String>{};
    final patternParts = splitPath(pattern);
    final pathParts = splitPath(path);

    if (patternParts.length != pathParts.length) return params;

    for (int i = 0; i < patternParts.length; i++) {
      if (patternParts[i].startsWith(':')) {
        final key = patternParts[i].substring(1);
        params[key] = pathParts[i];
      }
    }

    return params;
  }

  static Map<String, String> parseQueryParameters(String route) {
    final uri = Uri.parse(route.startsWith('/') ? route : '/$route');
    return Map<String, String>.from(uri.queryParameters);
  }
}

class RouteMatch {
  final Map<String, dynamic> routeConfig;
  final String path;
  final Map<String, String> parameters;

  const RouteMatch({
    required this.routeConfig,
    required this.path,
    required this.parameters,
  });
}
