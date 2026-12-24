import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/actions.dart';
import '../core/builtin_actions.dart';
import '../core/expr.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/node_view.dart';
import '../ui/rules.dart';
import 'host.dart';

/// Draws a piece.
typedef UiBuilder = Widget Function(UiBuild b);

/// Does a step. What it returns goes to the step's `into`, and to its `then` as `event`.
/// Throw [UiStop] to end the steps quietly; anything else thrown is a failure.
typedef UiActionHandler = FutureOr<Object?> Function(UiCall call);

/// Works out a value from its arguments.
typedef UiOperation = Object? Function(List<Object?> args);

/// Whether a field's value is fine: null, or what to say. [param] is `3` in `min:3`, and
/// an empty value never gets here.
typedef UiRule = String? Function(String value, String? param);

typedef UiFormat = String Function(Object? value);

/// Things a page can use by name. An app's [PixavelHost] is one itself; make a separate
/// one to share between apps or as a package, and name it in [PixavelHost.plugins].
///
/// A name the package already has replaces the package's own. The replacement can still
/// call the original with `b.builtIn()` or `call.builtIn()`.
abstract class PixavelPlugin {
  const PixavelPlugin();

  Map<String, UiBuilder> get components => const {};
  Map<String, UiActionHandler> get actions => const {};
  Map<String, UiOperation> get operations => const {};
  Map<String, UiRule> get rules => const {};
  Map<String, UiFormat> get formats => const {};
  Map<String, IconData> get icons => const {};
}

/// Everything there is by name, put together once: the package's own, then the plugins'
/// in order, then the host's. The last one wins.
class UiRegistry {
  UiRegistry(PixavelHost host) {
    for (final plugin in [...host.plugins, host]) {
      components.addAll(plugin.components);
      actions.addAll(plugin.actions);
      operations.addAll(plugin.operations);
      rules.addAll(plugin.rules);
      formats.addAll(plugin.formats);
      icons.addAll(plugin.icons);
    }
  }

  final Map<String, UiBuilder> components = {...builtInComponents};
  final Map<String, UiActionHandler> actions = {...builtInActions};
  final Map<String, UiOperation> operations = {...builtInOperations};
  final Map<String, UiRule> rules = {...builtInRules};
  final Map<String, UiFormat> formats = {};
  final Map<String, IconData> icons = {...builtInIcons};
}
