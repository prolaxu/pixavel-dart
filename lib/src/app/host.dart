import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/expr.dart';
import '../core/format.dart';
import '../ui/messages.dart';
import '../ui/theme.dart';
import 'client.dart';
import 'page_frame.dart';
import 'pixavel_page.dart';
import 'plugin.dart';
import 'session.dart';

/// What the server answered.
class UiResponse {
  const UiResponse(this.status, [this.body]);

  /// The HTTP status, or 0 when there was no connection.
  final int status;

  /// Decoded JSON.
  final Object? body;

  bool get ok => status >= 200 && status < 300;
}

/// A file on its way to the server. [read] is called again when it has to be sent twice.
class UiFile {
  const UiFile({required this.name, required this.length, required this.read});

  UiFile.bytes(this.name, List<int> bytes) : length = bytes.length, read = (() => Stream.value(bytes));

  final String name;
  final int length;
  final Stream<List<int>> Function() read;
}

/// One page of a list.
class UiRows {
  const UiRows(this.items, {required this.more});

  final List items;
  final bool more;
}

/// Everything a page needs from the app around it.
///
/// Only [request] must be written. Send it through the app's own HTTP client and it
/// carries the app's token, time limit and handling of a 401. The rest has a default.
abstract class PixavelHost extends PixavelPlugin {
  const PixavelHost();

  /// [path] is always on our own API, without a leading slash: `api/offers`.
  /// Answer a failure with its status instead of throwing; 0 means no connection.
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body});

  /// Who is signed in, for an app whose pages do that. Send `session.token` along in
  /// [request]; a 401 then renews it or ends the session.
  PixavelSession? get session => null;

  /// Sets of pieces, actions and rules made elsewhere. The host's own come after them.
  List<PixavelPlugin> get plugins => const [];

  /// An event each time the server says that [topic] has changed. [live] is how to hear it,
  /// as the server's manifest has it, and empty when that says nothing.
  ///
  /// Nothing is in an event: whoever hears it asks the server, which decides who may see
  /// what. The stream looks after its connection by itself, and gives an event when it is
  /// back, as something may have been missed. `pixavel_kit` has one for Laravel Reverb and
  /// Pusher.
  Stream<void> listen(String topic, Map<String, dynamic> live) => const Stream.empty();

  /// Opens a Pixavel page, and completes when the person comes back from it, with what
  /// that page gave to `back`. An app with its own router sends [to] there instead.
  Future<Object?> navigate(BuildContext context, String to, Map<String, dynamic> params, {bool replace = false}) {
    final navigator = Navigator.of(context);
    // An app may have put its Pixavel around one page only. The next page is not below that,
    // so it brings it along.
    final own = navigator.context.getInheritedWidgetOfExactType<Pixavel>() == null
        ? context.getInheritedWidgetOfExactType<Pixavel>()
        : null;
    final page = PixavelPage(to, params: params);
    final route = MaterialPageRoute<Object>(
      builder: (_) => own == null ? page : Pixavel(client: own.client, child: page),
    );
    return replace ? navigator.pushReplacement(route) : navigator.push(route);
  }

  /// Closes the popup or page on top. Whether that loses anything has been asked by now.
  void back(BuildContext context, [Object? result]) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop(result);
  }

  /// `Action::native(...)`: call, scan, pick a file, sign in. What it returns goes where
  /// the action's `into` says.
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) async {
    debugPrint('Pixavel: the app has no native action "$name".');
    return null;
  }

  /// Sends a photo, a signature or any other file, and gives back what a page keeps of it:
  /// its `name`, and what the server says in `data`, such as an `id`. Null when it was
  /// refused, after saying why. [to] is where, or else the app's usual place.
  Future<Map<String, Object?>?> upload(
    BuildContext context,
    UiFile file, {
    String? to,
    void Function(double done)? progress,
  }) => throw UnimplementedError('To send files, write `upload` in ${objectRuntimeType(this, 'the host')}.');

  void toast(BuildContext context, String message, String? tone) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), backgroundColor: tone == null ? null : theme.tone(context, tone)));

  /// The frame around a page. Look at `parts.options` for what the page itself asks.
  Widget buildPage(BuildContext context, UiPageParts parts) => PageFrame(parts);

  /// Shown while a page or a list is on its way.
  Widget buildLoading(BuildContext context) => const Loading();

  /// Nothing found, no connection, something wrong. [onRetry] is null when trying again
  /// would not help.
  Widget buildMessage(BuildContext context, String message, {VoidCallback? onRetry}) => CenteredMessage(
    message,
    action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: Text(word(UiWord.retry))),
  );

  PixavelTheme get theme => const PixavelTheme();

  /// `/storage/a.jpg` means nothing on a phone; make it a full address here.
  String imageUrl(String url) => url;

  /// Dates and numbers, by kind: `date`, `datetime`, `time` and `number`. For a new kind,
  /// [formats] is shorter.
  String format(String kind, Object? value) => formatValue(kind, asText(value));

  /// How a list of values goes into an address. This is how PHP reads one:
  /// `status[0]=open&status[1]=late`.
  Map<String, dynamic> encodeList(String name, List values) => {
    for (final (i, value) in values.indexed) '$name[$i]': value,
  };

  /// How the API is asked for one page of a list.
  Map<String, dynamic> pageQuery(int page, int perPage) => {'page': page, 'per_page': perPage};

  /// How the API is asked for an order. This is the way of JSON:API and of most packages
  /// for Laravel: `sort=-created_at` for the latest first.
  Map<String, dynamic> sortQuery(String field, {required bool descending}) => {'sort': descending ? '-$field' : field};

  /// The rows in a list's answer, and whether there are more. Understands a plain array
  /// and Laravel's `paginate()` and `simplePaginate()`, with or without resources.
  UiRows readRows(Object? body, int page, int perPage) {
    if (body is List) return UiRows(body, more: false);
    if (body is! Map || body['data'] is! List) return const UiRows([], more: false);

    final rows = body['data'] as List;
    final meta = body['meta'] is Map ? body['meta'] as Map : body;
    final links = body['links'] is Map ? body['links'] as Map : const {};
    final bool more;
    if (meta['last_page'] case final int last) {
      more = page < last;
    } else if (links.containsKey('next')) {
      more = links['next'] != null;
    } else if (body.containsKey('next_page_url')) {
      more = body['next_page_url'] != null;
    } else {
      more = rows.length >= perPage;
    }
    return UiRows(rows, more: more);
  }

  /// The language to ask for, such as `ne` or `en-GB`, if the server knows it. Null leaves
  /// it to the server.
  String? get language => null;

  /// What the server's manifest says for the words below, by the English ones.
  static final _words = Expando<Map>();

  /// [n] stands where `:n` is.
  String _say(String english, [String? n]) {
    final said = switch (_words[this]?[english]) {
      final String own when own.isNotEmpty => own,
      _ => english,
    };
    return n == null ? said : said.replaceAll(':n', n);
  }

  /// The words this package itself puts on screen. The server translates them along with
  /// the pages; an app that does it itself says so here.
  String word(UiWord word) => switch (word) {
    UiWord.retry => _say('Try again'),
    UiWord.failed => _say('Something went wrong.'),
    UiWord.offline => _say('No internet connection.'),
    UiWord.nothing => _say('Nothing here yet.'),
    UiWord.yes => _say('Yes'),
    UiWord.no => _say('Cancel'),
    UiWord.unavailable => _say('This page is not available.'),
    UiWord.updateApp => _say('Update the app to open this page.'),
    UiWord.required => _say('This is required.'),
    UiWord.invalid => _say('This does not look right.'),
    UiWord.search => _say('Search'),
    UiWord.done => _say('Done'),
    UiWord.next => _say('Next'),
    UiWord.previous => _say('Back'),
    UiWord.add => _say('Add'),
    UiWord.remove => _say('Remove'),
    UiWord.discardTitle => _say('Leave without saving?'),
    UiWord.discard => _say('Leave'),
    UiWord.stay => _say('Stay'),
    UiWord.sort => _say('Sort'),
    UiWord.all => _say('All'),
    UiWord.other => _say('Other'),
    UiWord.more => _say('Show more'),
    UiWord.signedOut => _say('Please sign in again.'),
    UiWord.show => _say('Show'),
    UiWord.hide => _say('Hide'),
  };

  /// What is said under a field that breaks [rule]. The number in `min:3` is [param]; it
  /// is an amount, a number of choices, or else a number of characters.
  String mistake(String rule, String? param, {bool isAmount = false, bool isList = false}) => switch (rule) {
    'required' => word(UiWord.required),
    'accepted' => _say('This has to be accepted.'),
    'email' => _say('Enter an email address.'),
    'number' || 'integer' => _say('Enter a number.'),
    'digits' => param == null ? _say('Enter only digits.') : _say('Enter :n digits.', param),
    'url' => _say('Enter an address that starts with https://.'),
    'same' => _say('The two are not the same.'),
    'after' => _say('This has to be after :n.', format('date', param)),
    'before' => _say('This has to be before :n.', format('date', param)),
    'min' when isAmount => _say('At least :n.', param),
    'min' when isList => _say('Choose at least :n.', param),
    'min' => _say('At least :n characters.', param),
    'max' when isAmount => _say('At most :n.', param),
    'max' when isList => _say('Choose at most :n.', param),
    'max' => _say('At most :n characters.', param),
    _ => word(UiWord.invalid),
  };

  /// "Step 2 of 4".
  String stepText(int step, int count) => 'Step $step of $count';
}

enum UiWord {
  retry,
  failed,
  offline,
  nothing,
  yes,
  no,
  unavailable,
  updateApp,
  required,
  invalid,
  search,
  done,
  next,
  previous,
  add,
  remove,
  discardTitle,
  discard,
  stay,
  sort,
  all,
  other,
  more,
  signedOut,
  show,
  hide,
}

/// For [PixavelClient] alone.
void speak(PixavelHost host, Map words) => PixavelHost._words[host] = words;

/// Asking the server from a piece or a native action of your own, as this package does.
extension HostRequests on PixavelHost {
  /// A request that always gives an answer, whatever the host does. A token that ran out is
  /// renewed on the way, and the request sent again; a [body] that can be read only once,
  /// such as a file, is therefore given as a function that makes it.
  Future<UiResponse> send(String method, String path, {Map<String, dynamic> query = const {}, Object? body}) async {
    final address = <String, dynamic>{};
    query.forEach((name, value) {
      // In an address `true` is only a word; 1 is what a server reads as yes.
      if (value is List) {
        address.addAll(encodeList(name, value));
      } else if (value != null) {
        address[name] = value is bool ? asText(value) : value;
      }
    });
    Future<UiResponse> ask() async => request(
      method,
      path,
      query: address.isEmpty ? null : address,
      body: body is FutureOr<Object?> Function() ? await body() : body,
    );
    try {
      return await (session?.guard(this, ask) ?? ask());
    } catch (error, stack) {
      reportError(error, stack);
      return const UiResponse(500);
    }
  }

  String failureText(UiResponse response) => switch (response.body) {
    // A 500 may hold a stack trace or a query; that is for the log and not for people.
    {'message': final String message} when message.isNotEmpty && response.status < 500 => message,
    _ => word(response.status == 0 ? UiWord.offline : UiWord.failed),
  };
}

void reportError(Object error, StackTrace stack) =>
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'pixavel'));
