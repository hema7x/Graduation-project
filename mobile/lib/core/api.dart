import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'app_state.dart';
import 'friendly_error.dart';

/// Set it when building: flutter run --dart-define=API_URL=http://192.168.1.5:3000
const _configured = String.fromEnvironment('API_URL');

/// The address of the server. In the browser the app and the API share one address.
String get serverUrl {
  if (kIsWeb) return _configured.isEmpty ? Uri.base.origin : _configured;
  if (app.server != null) return app.server!;
  if (_configured.isNotEmpty) return _configured;
  // An Android emulator sees the computer it runs on at this address.
  return defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:3000' : 'http://localhost:3000';
}

/// Turns what the user typed into a full address, or null if it is not one.
String? cleanServerAddress(String text) {
  final typed = text.trim();
  final uri = Uri.tryParse(typed.contains('://') ? typed : 'http://$typed');
  if (uri == null || uri.host.isEmpty || !['http', 'https'].contains(uri.scheme)) return null;
  return uri.origin;
}

/// Uses this server from now on, if an Urban AI server answers there.
Future<bool> connectToServer(String address) async {
  try {
    final response = await http.get(Uri.parse('$address/api/governorates')).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200 || jsonDecode(utf8.decode(response.bodyBytes)) is! List) return false;
  } catch (_) {
    return false;
  }
  app.setServer(address);
  return true;
}

/// Photos in the cloud have a full address, and photos on the server have only a path.
String photoAddress(String url) => url.startsWith('http') ? url : '$serverUrl$url';

/// An error whose message can be shown to the user.
class ApiError implements Exception {
  ApiError(this.status, [String message = '', Map<String, dynamic> fieldErrors = const {}])
      : message = friendlyError(status, message, fieldErrors);

  final int status;
  final String message;

  @override
  String toString() => message;
}

Future<dynamic> api(String path, {String method = 'GET', Object? body}) {
  final request = http.Request(method, Uri.parse('$serverUrl/api$path'));
  if (body != null) {
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(body);
  }
  return _send(request);
}

/// Sends a form with a photo, if there is one. [data] is sent as a JSON part named "data".
Future<dynamic> apiWithPhoto(String path, Uint8List? photo,
    {Map<String, String> fields = const {}, Map<String, dynamic>? data}) {
  final request = http.MultipartRequest('POST', Uri.parse('$serverUrl/api$path'))
    ..fields.addAll(fields);
  // Every photo was turned into a JPEG when it was chosen.
  if (photo != null) {
    request.files.add(http.MultipartFile.fromBytes('photo', photo, filename: 'photo.jpg', contentType: MediaType('image', 'jpeg')));
  }
  if (data != null) {
    request.files.add(http.MultipartFile.fromString('data', jsonEncode(data),
        contentType: MediaType('application', 'json')));
  }
  return _send(request);
}

/// Loads every page of a paged endpoint, for screens that search and filter on the phone.
Future<List<dynamic>> apiAll(String path) async {
  final items = <dynamic>[];
  for (var page = 0;; page++) {
    final data = await api('$path?page=$page&size=100');
    items.addAll(data['content']);
    if (data['last'] == true) return items;
  }
}

Future<dynamic> _send(http.BaseRequest request) async {
  final token = app.token;
  if (token != null) request.headers['Authorization'] = 'Bearer $token';

  final http.Response response;
  try {
    // The AI can take a while to look at a photo.
    response = await request.send().then(http.Response.fromStream).timeout(const Duration(seconds: 120));
  } catch (_) {
    throw ApiError(0);
  }

  if (response.statusCode == 401 && token != null && token == app.token) app.signOut(expired: true);

  dynamic data;
  try {
    if (response.bodyBytes.isNotEmpty) data = jsonDecode(utf8.decode(response.bodyBytes));
  } on FormatException {
    data = null;
  }
  if (response.statusCode >= 400) {
    final error = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    throw ApiError(response.statusCode, '${error['message'] ?? ''}', error['fieldErrors'] ?? const {});
  }
  return data;
}
