import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'config/app_config.dart';
import 'providers/store_manager.dart';
import 'router/app_router.dart';
import 'services/auth_session.dart';
import 'theme/app_theme.dart';

const _configUrl = String.fromEnvironment('CONFIG_URL');
const _flutterApiBaseUrl = String.fromEnvironment('FLUTTER_API_BASE_URL');
const _appEnv = String.fromEnvironment('APP_ENV');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BootstrapApp());
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  AppConfig? _config;
  StoreManager? _storeManager;
  AuthSession? _authSession;
  GoRouter? _router;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final config = await _resolveConfig();
      final storeManager = StoreManager();
      storeManager.initializeStores(config.getAllStores());
      await storeManager.restorePersistedStores();
      final authSession = AuthSession(storeManager);
      await authSession.restore(config);
      if (!mounted) return;
      setState(() {
        _config = config;
        _storeManager = storeManager;
        _authSession = authSession;
        _router = createAppRouter(config, storeManager);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Failed to load app config:\n$_error',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    if (_config == null ||
        _storeManager == null ||
        _authSession == null ||
        _router == null) {
      return const MaterialApp(
        home: Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return DynamicApp(
      config: _config!,
      storeManager: _storeManager!,
      authSession: _authSession!,
      router: _router!,
    );
  }

  Future<AppConfig> _resolveConfig() async {
    // Build flavors:
    //   prod: bundled asset + optional OTA CONFIG_URL override
    //   dev:  CONFIG_URL (remote JSON); fallback to bundled if unavailable
    final isProd = _appEnv == 'production';

    if (_configUrl.isNotEmpty) {
      try {
        final config = await AppConfig.loadFromUrl(_configUrl);

        // In production, override apiBaseUrl from dart-define if provided
        if (isProd && _flutterApiBaseUrl.isNotEmpty) {
          final overridden = config.environment.withApiBaseUrl(_flutterApiBaseUrl);
          return AppConfig(
            version: config.version,
            environment: overridden,
            capabilities: config.capabilities,
            broadcasting: config.broadcasting,
            theme: config.theme,
            router: config.router,
          );
        }

        return config;
      } catch (_) {
        if (!isProd) {
          // dev: fall back to bundled config when remote URL is unavailable.
        }
      }
    }

    // Always load from bundled asset as baseline
    return AppConfig.loadFromAsset('assets/app_structure.json');
  }
}

class DynamicApp extends StatelessWidget {
  final AppConfig config;
  final StoreManager storeManager;
  final AuthSession authSession;
  final GoRouter router;

  const DynamicApp({
    super.key,
    required this.config,
    required this.storeManager,
    required this.authSession,
    required this.router,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: storeManager),
        ChangeNotifierProvider.value(value: authSession),
      ],
      child: MaterialApp.router(
        title: 'Dynamic App',
        debugShowCheckedModeBanner: config.environment.showDebugBanner,
        theme: AppTheme.build(config),
        routerConfig: router,
      ),
    );
  }
}
