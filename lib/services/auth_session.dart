import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';
import '../providers/store_manager.dart';

class AuthSession extends ChangeNotifier {
  static const _tokenKey = 'auth_token';

  String? _token;
  final StoreManager _storeManager;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  AuthSession(this._storeManager);

  String? get token => _token;

  Map<String, String> get headers {
    if (_token == null || _token!.isEmpty) {
      return const {};
    }
    return {'Authorization': 'Bearer $_token'};
  }

  Future<void> restore(AppConfig config) async {
    final savedToken = await _secureStorage.read(key: _tokenKey);
    if (savedToken == null || savedToken.isEmpty) {
      return;
    }

    _token = savedToken;
    _storeManager.setValue('user', 'token', savedToken);

    try {
      final url = config.environment.resolveApiUrl('/auth/me');
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          ...headers,
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        _applyUserPayload(data['user'] as Map<String, dynamic>? ?? {});
        _storeManager.setValue('user', 'isLoggedIn', true);
        await _persistToken(savedToken);
      } else {
        await clear();
      }
    } catch (_) {
      // Keep saved token on transient network failures.
    }

    notifyListeners();
  }

  Future<void> persistFromStore() async {
    final token = _storeManager.readPath('user', 'token')?.toString();
    if (token == null || token.isEmpty) {
      await clear();
      return;
    }

    _token = token;
    _storeManager.setValue('user', 'isLoggedIn', true);
    await _persistToken(token);
    notifyListeners();
  }

  Future<void> clear() async {
    _token = null;
    _storeManager.resetStore('user');
    await _secureStorage.delete(key: _tokenKey);
    notifyListeners();
  }

  void applyResultMap(Map<String, dynamic> map, dynamic data) {
    map.forEach((responsePath, storePath) {
      final value = _readPath(data, responsePath);
      if (value == null) return;

      final target = storePath.toString();
      final parts = target.split('.');
      if (parts.length >= 2) {
        _storeManager.setValue(parts[0], parts.sublist(1).join('.'), value);
      }
    });

    final token = _storeManager.readPath('user', 'token')?.toString();
    if (token != null && token.isNotEmpty) {
      _token = token;
      _storeManager.setValue('user', 'isLoggedIn', true);
      _persistToken(token);
    }

    notifyListeners();
  }

  void _applyUserPayload(Map<String, dynamic> user) {
    if (user.containsKey('name')) {
      _storeManager.setValue('user', 'name', user['name']);
    }
    if (user.containsKey('email')) {
      _storeManager.setValue('user', 'email', user['email']);
    }
    if (user.containsKey('avatar')) {
      _storeManager.setValue('user', 'avatar', user['avatar']);
    }
    if (user.containsKey('orders_count')) {
      _storeManager.setValue('user', 'ordersCount', user['orders_count']);
    }
    if (user.containsKey('member_since')) {
      _storeManager.setValue('user', 'memberSince', user['member_since']);
    }
  }

  Future<void> _persistToken(String token) async {
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  dynamic _readPath(dynamic source, String path) {
    dynamic current = source;
    for (final part in path.split('.')) {
      if (current is Map) {
        current = current[part];
      } else {
        return null;
      }
    }
    return current;
  }
}
