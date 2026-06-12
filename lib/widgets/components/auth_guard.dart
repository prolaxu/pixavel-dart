import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/store_manager.dart';
import '../dynamic_widget_builder.dart';
import 'dynamic_button.dart';

class AuthGuardWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const AuthGuardWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return Consumer<StoreManager>(
      builder: (context, storeManager, child) {
        final isLoggedIn = storeManager.getStore('user')?.state['isLoggedIn'] == true;

        if (isLoggedIn) {
          return DynamicWidgetBuilder.build(
            children.first as Map<String, dynamic>,
            context,
            config,
            parameters,
          );
        }

        if (children.length > 1) {
          return DynamicWidgetBuilder.build(
            children[1] as Map<String, dynamic>,
            context,
            config,
            parameters,
          );
        }

        return _defaultFallback(context);
      },
    );
  }

  Widget _defaultFallback(BuildContext context) {
    final message = props['message'] as String? ?? 'Please sign in to continue.';
    final loginRoute = props['loginRoute'] as String? ?? '/login';
    final registerRoute = props['registerRoute'] as String? ?? '/register';

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 24),
          DynamicButton(
            props: {
              'label': {'text': 'Sign In'},
              'style': 'elevated',
              'action': {'type': 'navigate', 'route': loginRoute},
            },
            config: config,
            parameters: parameters,
          ),
          const SizedBox(height: 12),
          DynamicButton(
            props: {
              'label': {'text': 'Create Account'},
              'style': 'outlined',
              'action': {'type': 'navigate', 'route': registerRoute},
            },
            config: config,
            parameters: parameters,
          ),
        ],
      ),
    );
  }
}
