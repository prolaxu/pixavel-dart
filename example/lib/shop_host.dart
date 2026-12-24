import 'dart:convert';
import 'dart:io';

import 'package:pixavel/pixavel.dart';

/// All that Pixavel needs from an app: a way to send a request. A real app sends it
/// through the client it already has, with its token, instead of this one.
class ShopHost extends PixavelHost {
  ShopHost(this.server);

  final Uri server;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  @override
  Future<UiResponse> request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) async {
    final address = server
        .resolve(path)
        .replace(
          queryParameters: query?.map((key, value) => MapEntry(key, '$value')),
        );
    try {
      final request = await _http.openUrl(method, address);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      return UiResponse(
        response.statusCode,
        text.isEmpty ? null : jsonDecode(text),
      );
    } on IOException {
      return const UiResponse(0);
    }
  }
}
