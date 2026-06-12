# FlutterPHP Renderer

JSON-driven Flutter app. Define your UI in PHP — this renderer parses `app_structure.json` at runtime and builds the entire app.

**You never write Flutter widgets.** Every screen, component, route, store, and theme comes from the PHP backend.

## How it works

```
PHP Backend → app_structure.json → Flutter Renderer → iOS / Android / Web / Linux
```

## Setup

```bash
git clone https://github.com/prolaxu/flutter-php-renderer.git myapp
cd myapp
flutter pub get
```

## Run

```bash
# Dev: load manifest from local PHP server
flutter run --dart-define=CONFIG_URL=http://localhost:8000/api/app-structure

# Production: bundled manifest + optional OTA
flutter run --release \
  --dart-define=APP_ENV=production \
  --dart-define=FLUTTER_API_BASE_URL=https://api.example.com/api
```

## Structure

```
lib/
├── main.dart                    # Bootstrap + config loading
├── config/app_config.dart        # Manifest parsing (Environment, Theme, Router)
├── router/app_router.dart        # GoRouter setup + auth redirect
├── services/auth_session.dart    # Token storage + /auth/me
├── providers/
│   ├── store_manager.dart        # Reactive stores + computed fields
│   └── item_data_scope.dart      # Per-item data context
├── engine/store_action_executor.dart  # addToCart, removeFromCart, etc.
├── utils/
│   ├── action_handler.dart       # 20 action types (navigate, apiCall, showModal, …)
│   ├── expression_resolver.dart  # {{store.xxx}} and {{item.xxx}} bindings
│   ├── item_mapping.dart         # API field → widget prop mapping
│   └── route_utils.dart          # Path matching + param extraction
├── theme/app_theme.dart          # Dynamic theme from manifest
└── widgets/
    ├── dynamic_widget_builder.dart   # Component dispatch (33 types)
    ├── scaffold_with_bottom_nav.dart # Tabbed navigation
    └── components/                   # 28 widget implementations
```

## Requirements

- Flutter SDK 3.12+
- Running PHP backend with [prolaxu/flutter-php](https://github.com/prolaxu/flutter-php)

## License

MIT — Laxman Adhikari
