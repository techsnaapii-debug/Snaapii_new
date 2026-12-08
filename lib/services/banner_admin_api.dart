import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_api.dart';

class BannerAdminApi {
  static Future<String> signIn(String email, String password) async {
    final response = await _send(
      http.Request('POST', _uri('/api/admin/auth/login'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'email': email, 'password': password}),
    );
    final data = response['data'];
    final token =
        response['token'] ??
        response['access_token'] ??
        (data is Map ? data['token'] ?? data['access_token'] : null);
    if (token is! String || token.isEmpty) {
      throw const ApiException('Admin sign-in did not return a session.');
    }
    return token;
  }

  static Future<List<Map<String, dynamic>>> list(String token) async {
    final response = await _send(
      http.Request('GET', _uri('/api/banners')),
      token: token,
    );
    final data = response['data'];
    if (data is! List) {
      throw const ApiException('The server returned an invalid banner list.');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  static Future<Map<String, dynamic>> details(String token, int id) async {
    final response = await _send(
      http.Request('GET', _uri('/api/banners/$id')),
      token: token,
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('The server returned an invalid banner.');
    }
    return data;
  }

  static Future<void> save({
    required String token,
    int? id,
    required String headline,
    required String subheadline,
    List<int>? image,
    String? filename,
  }) async {
    if (id == null && (image == null || filename == null)) {
      throw const ApiException('Choose a banner image.');
    }
    final request =
        http.MultipartRequest(
            id == null ? 'POST' : 'PUT',
            _uri(id == null ? '/api/banners' : '/api/banners/$id'),
          )
          ..fields['headline'] = headline
          ..fields['subheadline'] = subheadline;
    if (image != null && filename != null) {
      request.files.add(
        http.MultipartFile.fromBytes('image', image, filename: filename),
      );
    }
    await _send(request, token: token);
  }

  static Future<void> delete(String token, int id) async {
    await _send(http.Request('DELETE', _uri('/api/banners/$id')), token: token);
  }

  static Uri _uri(String path) => Uri.parse('${AuthApi.baseUrl}$path');

  static Future<Map<String, dynamic>> _send(
    http.BaseRequest request, {
    String? token,
  }) async {
    final client = http.Client();
    try {
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (AuthApi.usesNgrok) {
        request.headers['ngrok-skip-browser-warning'] = '1';
      }
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) {
        throw const ApiException('The server returned an unexpected response.');
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          body['status'] == 'fail' ||
          body['status'] == 'error' ||
          body['status'] == false) {
        throw ApiException(
          body['message']?.toString() ?? 'Banner request failed.',
        );
      }
      return body;
    } on TimeoutException {
      throw const ApiException('The server did not respond in time.');
    } on http.ClientException {
      throw const ApiException('Could not connect to the backend.');
    } on FormatException {
      throw const ApiException('The server returned an unexpected response.');
    } finally {
      client.close();
    }
  }
}
