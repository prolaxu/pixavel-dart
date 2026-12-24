import 'actions.dart';
import 'expr.dart';
import 'json.dart';

/// A page as the server described it, compiled and ready to draw any number of times.
class UiDefinition {
  UiDefinition._(Map json, {required this.body})
    : title = Expr.compile(json['title']),
      state = json['state'],
      onLoad = UiAction.list(json['onLoad']),
      every = _seconds(json['every']),
      listen = [for (final topic in asList(json['listen'])) Expr.compile(topic)],
      actions = UiNode.list(json['actions']),
      footer = UiNode.maybe(json['footer']),
      confirmLeave = json['confirmLeave'] == true,
      options = asMap(json['options']).cast();

  /// The newest format this package can draw. `schema` in spec/page.schema.json.
  static const schema = 1;

  factory UiDefinition.parse(Map json) {
    if (json['schema'] case final num version when version > schema) throw const UiTooNew();
    final body = UiNode.maybe(json['body']);
    if (body == null) throw const FormatException('The page has no body.');
    return UiDefinition._(json, body: body);
  }

  final Expr title;
  final Object? state;
  final List<UiAction> onLoad;

  /// Less than a second is a mistake and not a wish: zero would load without end.
  static Duration? _seconds(Object? json) =>
      json is num && json.isFinite && json >= 1 ? Duration(milliseconds: (json * 1000).round()) : null;

  /// How often everything is loaded again while the page is in front.
  final Duration? every;

  /// What the server says when it changes, so that everything is loaded again right away.
  final List<Expr> listen;
  final List<UiNode> actions;
  final UiNode body;
  final UiNode? footer;

  /// Ask before leaving with changes that were not saved.
  final bool confirmLeave;

  /// For the app's own `buildPage`; this package does not look at them.
  final Map<String, dynamic> options;
}

/// The page needs a newer app.
class UiTooNew implements Exception {
  const UiTooNew();
}

/// One piece of a page.
class UiNode {
  UiNode._(Map json)
    : type = asText(json['type']),
      props = _map(json['props'], Expr.compile),
      model = _maybe(json['model']),
      condition = _maybe(json['if']),
      on = _map(json['on'], UiAction.list),
      slots = _map(json['slots'], list),
      children = list(json['children']),
      fallback = maybe(json['fallback']);

  static UiNode? maybe(Object? json) => json is Map ? UiNode._(json) : null;

  static List<UiNode> list(Object? json) => [for (final node in asMaps(json)) UiNode._(node)];

  final String type;
  final Map<String, Expr> props;

  /// The path a control edits. An expression, as inside `each` it holds the position.
  final Expr? model;
  final Expr? condition;
  final Map<String, List<UiAction>> on;
  final Map<String, List<UiNode>> slots;
  final List<UiNode> children;

  /// Drawn instead by an app that does not know [type].
  final UiNode? fallback;

  /// The state that redraws this node, besides its [model]. Its children look after
  /// their own.
  late final Set<String> watches = {
    ...?condition?.watches,
    for (final prop in props.values) ...prop.watches,
    // Tabs and steps leave out the ones that are hidden.
    if (type == 'tabs' || type == 'steps')
      for (final child in children) ...?child.condition?.watches,
  };

  /// Has a control in it, at any depth.
  late final bool edits =
      model != null ||
      children.any((child) => child.edits) ||
      slots.values.any((nodes) => nodes.any((node) => node.edits));

  /// Scrolls by itself and so takes all the height there is: a list, or something that
  /// stands around one.
  late final bool fills =
      type == 'list' ||
      (type == 'table' && props.containsKey('url')) ||
      (!_natural.contains(type) && children.any((child) => child.fills));

  /// Pieces as high as what is in them, whatever that is.
  static const _natural = {'row', 'wrap', 'card', 'scroll', 'each', 'steps', 'table', 'carousel', 'cover'};

  static Expr? _maybe(Object? json) => json == null ? null : Expr.compile(json);

  static Map<String, T> _map<T>(Object? json, T Function(Object?) parse) => {
    for (final e in asMap(json).entries) '${e.key}': parse(e.value),
  };
}
