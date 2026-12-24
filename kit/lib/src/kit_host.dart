import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:pixavel/pixavel.dart';
import 'package:url_launcher/url_launcher.dart';

import 'live_socket.dart';
import 'signature.dart';

/// Talks to one server, and does what `Ui::file()` and `Action::native('open')` ask.
///
/// Extend it for pieces, formats and native actions of your own, and call `super.native`
/// for the rest.
class KitHost extends PixavelHost {
  KitHost(this.server, {this.session, this.uploads = 'api/files', this.plugins = const [], http.Client? client})
    : _http = client ?? http.Client();

  final Uri server;

  /// The language the person chose with `Action::language('ne')`, or else the phone's.
  final ValueNotifier<String?> chosenLanguage = ValueNotifier(null);

  @override
  String get language => chosenLanguage.value ?? PlatformDispatcher.instance.locale.toLanguageTag();

  @override
  final PixavelSession? session;

  /// Maps, a scanner, or whatever else the pages use.
  @override
  final List<PixavelPlugin> plugins;

  /// Where files go that do not say where: `Ui::file(..., to: 'api/photos')`.
  final String uploads;
  final http.Client _http;

  static const _patience = Duration(seconds: 20), _patienceForFiles = Duration(minutes: 5);

  /// What an open link may start. A page is data, and data must not start just anything.
  static const _links = {'https', 'http', 'tel', 'mailto', 'sms', 'geo'};

  /// A [body] that is an [http.MultipartFile] is sent as a file, and any other as JSON.
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    final address = _address(path, query);
    final http.BaseRequest request;
    if (body is http.MultipartFile) {
      request = http.MultipartRequest(method, address)..files.add(body);
    } else {
      final plain = request = http.Request(method, address);
      if (body != null) {
        plain.headers['Content-Type'] = 'application/json';
        plain.body = jsonEncode(body);
      }
    }
    request.headers['Accept'] = 'application/json';
    request.headers['Accept-Language'] = language;
    if (session?.token case final token?) request.headers['Authorization'] = 'Bearer $token';
    try {
      final sent = _http.send(request).then(http.Response.fromStream);
      final response = await sent.timeout(body is http.MultipartFile ? _patienceForFiles : _patience);
      return UiResponse(response.statusCode, _read(response));
    } on http.ClientException {
      return const UiResponse(0);
    } on TimeoutException {
      return const UiResponse(0);
    }
  }

  LiveSocket? _live;
  String? _liveAs;

  /// Through the server's own Reverb or Pusher, and only when it has one.
  @override
  Stream<void> listen(String topic, Map<String, dynamic> live) {
    if (live['key'] is! String || live['host'] is! String) return const Stream.empty();
    // Another person must not listen on with the leave of the one before.
    final now = '${session?.user} ${jsonEncode(live)}';
    if (now != _liveAs) {
      _liveAs = now;
      _live = LiveSocket(live, authorize: (id, channel) => _mayListen('${live['auth']}', id, channel));
    }
    return _live!.listen(topic);
  }

  Future<String?> _mayListen(String path, String socketId, String channel) async {
    final response = await send('POST', path, body: {'socket_id': socketId, 'channel_name': channel});
    return switch (response.body) {
      {'auth': final String auth} when response.ok => auth,
      _ => null,
    };
  }

  @override
  Map<String, UiBuilder> get components => const {'signature': SignatureInput.new};

  @override
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) => switch (name) {
    'pick_file' => _pick(context, args),
    'open' => _open('${args['url']}'),
    'language' => Future.sync(() {
      chosenLanguage.value = args['to'] is String && args['to'] != '' ? '${args['to']}' : null;
      return null;
    }),
    _ => super.native(context, name, args),
  };

  Uri _address(String path, Map<String, dynamic>? query) {
    final address = server.resolve(path);
    // The token is for this server alone.
    if (address.origin != server.origin) throw ArgumentError.value(path, 'path', 'is not on ${server.origin}');
    return query == null
        ? address
        : address.replace(queryParameters: query.map((name, value) => MapEntry(name, '$value')));
  }

  static Object? _read(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      // An empty answer, or the page a proxy shows when the server is down.
      return null;
    }
  }

  static Future<bool> _open(String url) async {
    final link = Uri.tryParse(url);
    if (link == null || !_links.contains(link.scheme)) return false;
    return launchUrl(link, mode: LaunchMode.externalApplication);
  }

  /// Lets the person choose, sends each file as `file`, and gives back what the server
  /// says in `data` with the file's name.
  Future<Object?> _pick(BuildContext context, Map<String, dynamic> args) async {
    final accept = [
      if (args['accept'] case final List list)
        for (final kind in list) '$kind'.toLowerCase(),
    ];
    final type = accept.isEmpty
        ? FileType.any
        : accept.every((kind) => kind == 'image')
        ? FileType.image
        : FileType.custom;
    final extensions = type == FileType.custom
        ? [
            for (final kind in accept) ...kind == 'image' ? const ['jpg', 'jpeg', 'png', 'webp', 'heic'] : [kind],
          ]
        : null;
    final isMultiple = args['multiple'] == true;
    final files = isMultiple
        ? await FilePicker.pickFiles(type: type, allowedExtensions: extensions)
        : [?await FilePicker.pickFile(type: type, allowedExtensions: extensions)];

    final to = args['to'], progress = args['progress'], done = <Map<String, Object?>>[];
    for (final file in files) {
      final length = await file.length();
      // Some places a file can come from do not say how long it is.
      final sent = length == null
          ? UiFile.bytes(file.name, await file.readAsBytes())
          : UiFile(name: file.name, length: length, read: file.readAsByteStream);
      if (!context.mounted) break;
      final kept = await upload(
        context,
        sent,
        to: to is String ? to : null,
        progress: progress is void Function(double) ? (part) => progress((done.length + part) / files.length) : null,
      );
      // The ones before this one arrived, and are kept.
      if (kept == null) break;
      done.add(kept);
    }
    if (done.isEmpty) return null;
    return isMultiple ? done : done.first;
  }

  @override
  Future<Map<String, Object?>?> upload(
    BuildContext context,
    UiFile file, {
    String? to,
    void Function(double done)? progress,
  }) async {
    Stream<List<int>> read() {
      var sent = 0;
      return file.read().map((bytes) {
        sent += bytes.length;
        if (file.length > 0) progress?.call(sent / file.length);
        return bytes;
      });
    }

    // Made anew when the token ran out and the file has to be sent again.
    final response = await send(
      'POST',
      to ?? uploads,
      body: () async => http.MultipartFile('file', read(), file.length, filename: file.name),
    );
    if (!response.ok) {
      if (context.mounted) toast(context, _why(response), 'danger');
      return null;
    }
    final data = switch (response.body) {
      {'data': final Map data} => data,
      _ => const <String, Object?>{},
    };
    return {'name': file.name, for (final e in data.entries) '${e.key}': e.value};
  }

  /// Laravel says what is wrong with the file itself under its name.
  String _why(UiResponse response) => switch (response.body) {
    {'errors': {'file': [final String why, ...]}} when response.status == 422 => why,
    _ => failureText(response),
  };
}
