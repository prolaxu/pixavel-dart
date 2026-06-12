import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';
import '../engine/store_action_executor.dart';
import '../providers/store_manager.dart';
import '../services/auth_session.dart';
import '../utils/expression_resolver.dart';
import '../utils/route_utils.dart';
import '../widgets/components/modal.dart';

class ActionHandler {
  static Future<void> execute(
    Map<String, dynamic> action,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) async {
    final type = action['type'] as String;
    final storeManager = context.read<StoreManager>();
    final storeName = action['store'] as String?;

    switch (type) {
      case 'navigate':
      case 'navigateAfterAuth':
        await _navigate(action, context, storeManager, parameters, itemData: itemData);
        break;

      case 'goBack':
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(config.initialRoute);
        }
        break;

      case 'apiCall':
        await _apiCall(action, context, config, storeManager, parameters, itemData);
        break;

      case 'native':
        await _nativeAction(action, context, config, parameters, itemData);
        break;

      case 'showModal':
        await _showModal(action, context, config);
        break;

      case 'OpenCamera':
      case 'RegisterPushToken':
      case 'PusherConnect':
      case 'PusherSubscribe':
      case 'SocketConnect':
      case 'SocketEmit':
        await _unimplementedAction(action, type, context);
        break;

      case 'addToCart':
        StoreActionExecutor.execute(
          action,
          storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        if (action['onSuccess'] != null && context.mounted) {
          await execute(
            Map<String, dynamic>.from(action['onSuccess'] as Map),
            context,
            config,
            parameters,
            itemData: itemData,
          );
        }
        break;

      case 'removeFromCart':
      case 'updateCartQuantity':
        StoreActionExecutor.execute(
          action,
          storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        if (action['onSuccess'] != null && context.mounted) {
          await execute(
            Map<String, dynamic>.from(action['onSuccess'] as Map),
            context,
            config,
            parameters,
            itemData: itemData,
          );
        }
        break;

      case 'clearStore':
        if (storeName == 'user') {
          await context.read<AuthSession>().clear();
        } else {
          StoreActionExecutor.execute(
            action,
            storeManager,
            parameters: parameters,
            itemData: itemData,
          );
        }
        if (action['onSuccess'] != null && context.mounted) {
          await execute(
            Map<String, dynamic>.from(action['onSuccess'] as Map),
            context,
            config,
            parameters,
            itemData: itemData,
          );
        }
        break;

      case 'setStoreValue':
      case 'updateState':
      case 'increment':
      case 'decrement':
        StoreActionExecutor.execute(
          action,
          storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        if (action['onSuccess'] != null && context.mounted) {
          await execute(
            Map<String, dynamic>.from(action['onSuccess'] as Map),
            context,
            config,
            parameters,
            itemData: itemData,
          );
        }
        break;

      default:
        break;
    }
  }

  static Future<void> _navigate(
    Map<String, dynamic> action,
    BuildContext context,
    StoreManager storeManager,
    Map<String, String> parameters, {
    Map<String, dynamic>? itemData,
  }) async {
    var route = action['route'] as String?;
    if (action['type'] == 'navigateAfterAuth') {
      final redirect = parameters['redirect'];
      if (redirect != null && redirect.isNotEmpty) {
        final decoded = Uri.decodeComponent(redirect);
        final uri = Uri.parse(decoded.startsWith('/') ? decoded : '/$decoded');
        if (context.mounted) {
          context.go(uri.toString());
        }
        return;
      }
      route = action['fallbackRoute'] as String? ?? '/profile';
    }
    var resolvedRoute = route ?? '/';
    resolvedRoute = ExpressionResolver.resolveValue(
      resolvedRoute,
      storeManager: storeManager,
      parameters: parameters,
      itemData: itemData,
    ).toString();
    for (final entry in parameters.entries) {
      resolvedRoute = resolvedRoute.replaceAll(':${entry.key}', entry.value);
    }

    final query = action['query'] as Map<String, dynamic>?;
    final storeTarget = action['store'] as String?;

    if (query != null && storeTarget != null) {
      query.forEach((key, value) {
        storeManager.setValue(storeTarget, key.toString(), value);
      });
    }

    final queryParams = <String, String>{};
    if (query != null) {
      query.forEach((key, value) {
        queryParams[key.toString()] = value.toString();
      });
    }

    final location = Uri(
      path: RouteUtils.pathOnly(resolvedRoute),
      queryParameters: queryParams.isEmpty ? null : queryParams,
    ).toString();

    context.go(location);
  }

  static Future<void> _apiCall(
    Map<String, dynamic> action,
    BuildContext context,
    AppConfig config,
    StoreManager storeManager,
    Map<String, String> parameters,
    Map<String, dynamic>? itemData,
  ) async {
    var url = action['url'] as String;
    final method = action['method'] as String? ?? 'GET';
    Map<String, dynamic>? body = action['body'] as Map<String, dynamic>?;

    url = ExpressionResolver.resolveValue(
      url,
      storeManager: storeManager,
      parameters: parameters,
      itemData: itemData,
    ) as String;

    if (body != null) {
      body = ExpressionResolver.resolveMap(
        body,
        storeManager: storeManager,
        parameters: parameters,
        itemData: itemData,
      );
    }

    final authSession = context.read<AuthSession>();

    final response = await _makeApiCall(
      url,
      method,
      body,
      config,
      authHeaders: authSession.headers,
    );

    if (!context.mounted) return;

    if (response.statusCode == 401) {
      await authSession.clear();
      if (context.mounted) {
        context.go(config.environment.guestRedirectRoute);
      }
      return;
    }

    if (response.success && action['resultMap'] is Map) {
      authSession.applyResultMap(
        Map<String, dynamic>.from(action['resultMap'] as Map),
        response.data,
      );
    }

    if (response.success && action.containsKey('onSuccess')) {
      final onSuccess = action['onSuccess'] as Map<String, dynamic>;
      if (context.mounted) {
        await execute(onSuccess, context, config, parameters, itemData: itemData);
      }
    } else if (!response.success && action.containsKey('onError')) {
      final onError = _withApiErrorMessage(
        Map<String, dynamic>.from(action['onError'] as Map),
        response,
      );
      if (context.mounted) {
        await execute(onError, context, config, parameters, itemData: itemData);
      }
    }
  }

  static Map<String, dynamic> _withApiErrorMessage(
    Map<String, dynamic> onError,
    ApiResponse response,
  ) {
    final message = _extractApiMessage(response.data);
    if (message == null) return onError;

    if (onError['type'] == 'native') {
      final params = Map<String, dynamic>.from(
        onError['params'] as Map? ?? {},
      );
      params['body'] = message;
      return {...onError, 'params': params};
    }

    return onError;
  }

  static String? _extractApiMessage(dynamic data) {
    if (data is! Map) return null;
    final message = data['message'];
    if (message is String && message.isNotEmpty) return message;
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) {
        return first.first.toString();
      }
    }
    return null;
  }

  static Future<void> _unimplementedAction(
    Map<String, dynamic> action,
    String type,
    BuildContext context,
  ) async {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action "$type" is not yet implemented.')),
      );
    }
    if (action.containsKey('onSuccess') && context.mounted) {
      final cfg = context.read<AppConfig>();
      await execute(
        Map<String, dynamic>.from(action['onSuccess'] as Map),
        context,
        cfg,
        const {},
      );
    }
  }

  static Future<void> _showModal(
    Map<String, dynamic> action,
    BuildContext context,
    AppConfig config,
  ) async {
    final content = action['content'] as Map<String, dynamic>;
    await ModalWidget.showFromAction(context, content, config);

    if (action.containsKey('onSuccess') && context.mounted) {
      await execute(
        Map<String, dynamic>.from(action['onSuccess'] as Map),
        context,
        config,
        const {},
      );
    }
  }

  static Future<void> _nativeAction(
    Map<String, dynamic> action,
    BuildContext context,
    AppConfig config,
    Map<String, String> parameters,
    Map<String, dynamic>? itemData,
  ) async {
    final plugin = action['plugin'] as String? ?? '';
    final method = action['method'] as String? ?? '';
    final params = action['params'] as Map<String, dynamic>? ?? {};

    if (plugin == 'notification' && method == 'show' && context.mounted) {
      final title = params['title']?.toString() ?? '';
      final body = params['body']?.toString() ?? '';
      final message = title.isEmpty
          ? body
          : body.isEmpty
              ? title
              : '$title\n$body';

      if (message.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }

    if (action.containsKey('onSuccess') && context.mounted) {
      await execute(
        Map<String, dynamic>.from(action['onSuccess'] as Map),
        context,
        config,
        parameters,
        itemData: itemData,
      );
    }
  }

  static Future<ApiResponse> _makeApiCall(
    String url,
    String method,
    Map<String, dynamic>? body,
    AppConfig config, {
    Map<String, String> authHeaders = const {},
  }) async {
    final fullUrl = Uri.parse(config.environment.resolveApiUrl(url));
    final headers = {
      'Content-Type': 'application/json',
      ...authHeaders,
    };
    try {
      http.Response response;
      if (method == 'POST') {
        response = await http.post(
          fullUrl,
          headers: headers,
          body: jsonEncode(body),
        ).timeout(const Duration(seconds: 30));
      } else if (method == 'PUT') {
        response = await http.put(
          fullUrl,
          headers: headers,
          body: jsonEncode(body),
        ).timeout(const Duration(seconds: 30));
      } else if (method == 'DELETE') {
        response = await http.delete(fullUrl, headers: headers).timeout(const Duration(seconds: 30));
      } else {
        response = await http.get(fullUrl, headers: headers).timeout(const Duration(seconds: 30));
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = _safeJsonDecode(response.body);
        return ApiResponse(success: true, data: decoded, statusCode: response.statusCode);
      }

      dynamic decoded = _safeJsonDecode(response.body);

      return ApiResponse(
        success: false,
        data: decoded,
        error: 'HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    } catch (e) {
      return ApiResponse(success: false, error: e.toString(), statusCode: 0);
    }
  }

  static dynamic _safeJsonDecode(String body) {
    if (body.isEmpty) return {};
    try {
      return jsonDecode(body);
    } catch (_) {
      return {};
    }
  }
}

class ApiResponse {
  final bool success;
  final dynamic data;
  final String? error;
  final int statusCode;

  ApiResponse({required this.success, this.data, this.error, this.statusCode = 0});
}
