/// Reading JSON that may not be what it should be. A wrong type is treated as missing,
/// so that a mistake on the server costs one piece of a page and not the page.
library;

Map asMap(Object? json) => json is Map ? json : const {};

List asList(Object? json) => json is List ? json : const [];

String? asString(Object? json) => json is String ? json : null;

/// The objects in a list, without anything else that got into it.
Iterable<Map> asMaps(Object? json) => asList(json).whereType<Map>();
