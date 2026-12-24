/// Draws Flutter pages from the JSON a Pixavel server writes.
///
/// * One page of an app you already have: put a [Pixavel] above the navigator and open a
///   [PixavelPage], or a [PixavelView] inside a screen of your own.
/// * A whole app: `runApp(PixavelApp(client: PixavelClient(MyHost())))`.
/// * More pieces, actions and rules: a [PixavelPlugin], or the same getters in your host.
library;

export 'src/app/client.dart';
export 'src/app/host.dart' hide reportError, speak;
export 'src/app/page_frame.dart';
export 'src/app/pixavel_app.dart';
export 'src/app/pixavel_page.dart';
export 'src/app/plugin.dart' hide UiRegistry;
export 'src/app/session.dart';
export 'src/core/actions.dart' show UiCall, UiFailed, UiStop;
export 'src/core/expr.dart' show asNumber, asText, truthy;
export 'src/core/format.dart';
export 'src/core/state.dart' show UiState;
export 'src/ui/control.dart';
export 'src/ui/fitted_row.dart' show FittedRow, Grow;
export 'src/ui/messages.dart';
export 'src/ui/node_view.dart' show UiBuild;
export 'src/ui/theme.dart';
