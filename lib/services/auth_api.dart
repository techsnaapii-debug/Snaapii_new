import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class AuthApi {
  static const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _liveBaseUrl = 'https://bash-varsity-penny.ngrok-free.dev';
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';
  static const _sessionKey = 'auth_session';
  static const _storage = FlutterSecureStorage();
  static final _sessionEvents = StreamController<DateTime?>.broadcast();
  static Stream<DateTime?> get sessionEvents => _sessionEvents.stream;

  static Map<String, dynamic>? _decodeMap(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static Future<({String? token, Map<String, dynamic>? user, bool legacy})>
  _readSession() async {
    final raw = await _storage.read(key: _sessionKey);
    if (raw != null) {
      final session = _decodeMap(raw);
      final user = session?['user'];
      final token = session?['token'];
      return (
        token: token is String ? token : null,
        user: user is Map<String, dynamic> ? user : null,
        legacy: false,
      );
    }
    return (
      token: await _storage.read(key: _tokenKey),
      user: _decodeMap(await _storage.read(key: _userKey)),
      legacy: true,
    );
  }

  static Future<String?> readToken() async => (await _readSession()).token;

  static Future<Map<String, dynamic>?> readUser() async =>
      (await _readSession()).user;

  static Future<void> _writeSession(
    String token,
    Map<String, dynamic> user, {
    bool notify = true,
  }) async {
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({'token': token, 'user': user}),
    );
    if (notify) _sessionEvents.add(_tokenExpiry(token));
  }

  static Future<void> _sessionWrites = Future.value();

  static Future<void> _updateSession(Future<void> Function() update) {
    final next = _sessionWrites.then((_) => update());
    _sessionWrites = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  static Future<void> saveUser(Map<String, dynamic> user) =>
      _updateSession(() async {
        final session = await _readSession();
        final token = session.token;
        final current = session.user;
        if (token == null ||
            current == null ||
            user['user_id'] != current['user_id']) {
          return;
        }
        await _writeSession(token, {
          ...user,
          'rtype_id': _role(current),
        }, notify: false);
      });

  static Future<void> clearToken({String? expectedToken}) =>
      _updateSession(() async {
        if (expectedToken != null && await readToken() != expectedToken) return;
        await _deleteSession();
      });

  static Future<void> _deleteSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _sessionKey);
    _sessionEvents.add(null);
  }

  static Future<void> _expireSession(String? token) => _updateSession(() async {
    final current = await _readSession();
    if (current.token != token || (token == null && current.user == null)) {
      return;
    }
    await _deleteSession();
  });

  static Future<DateTime?> activeSessionExpiry() async {
    final session = await _readSession();
    final token = session.token;
    final user = session.user;
    final role = _role(user);
    if (token != null &&
        user != null &&
        role != null &&
        const {2, 3}.contains(role) &&
        _matchesAccount(token, user, role)) {
      return _tokenExpiry(token);
    }
    if (token != null || user != null) await _expireSession(token);
    return null;
  }

  static Future<bool> hasActiveSession() async =>
      await activeSessionExpiry() != null;

  /// Ends the server session when possible, then always removes the local
  /// session so the user cannot remain signed in on this device.
  static Future<void> logout() async {
    try {
      await request('POST', '/api/auth/logout');
    } on ApiException {
      // Local sign-out must still succeed if the device is offline or the
      // token has already expired.
    } finally {
      await clearToken();
    }
  }

  static Future<void> deleteCurrentAccount() async {
    if (await readToken() == null) {
      throw const ApiException('Please log in again.');
    }
    await request('DELETE', '/api/auth/delete-account');
    await clearToken();
  }

  /// Returns a role only after the backend accepts the stored session.
  /// Connectivity and server errors remain retryable without clearing it.
  static Future<int?> verifyStoredSessionRole() async {
    final session = await _readSession();
    final token = session.token;
    final user = session.user;
    final role = _role(user);
    if (token == null ||
        user == null ||
        role == null ||
        !const {2, 3}.contains(role) ||
        !_matchesAccount(token, user, role) ||
        (session.legacy &&
            _jwtPayload(token)?['user_id']?.toString() !=
                user['user_id']?.toString())) {
      if (token != null || user != null) await _expireSession(token);
      return null;
    }
    try {
      await request('GET', '/api/fcm/unread-count');
    } on ApiException catch (error) {
      if (error.statusCode != 401) rethrow;
      await _expireSession(token);
      return null;
    }
    final current = await _readSession();
    if (current.token != token ||
        current.user?['user_id'] != user['user_id'] ||
        _role(current.user) != role) {
      return null;
    }
    await _updateSession(() async {
      if (await _storage.read(key: _sessionKey) == null &&
          await readToken() == token) {
        await _writeSession(token, {...user, 'rtype_id': role});
      }
    });
    return await readToken() == token ? role : null;
  }

  static Future<bool> validateStoredSession() async {
    try {
      return await verifyStoredSessionRole() != null;
    } on ApiException {
      return false;
    }
  }

  static int? _role(Map? user) =>
      int.tryParse('${user?['rtype_id'] ?? user?['usertype_id']}');

  static Map<String, dynamic>? _jwtPayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      return _decodeMap(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
    } on FormatException {
      return null;
    }
  }

  static DateTime? _tokenExpiry(String token) {
    final seconds = int.tryParse('${_jwtPayload(token)?['exp']}');
    if (seconds == null || seconds <= 0 || seconds > 8640000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  }

  static bool _matchesAccount(String token, Map user, int role) {
    final payload = _jwtPayload(token);
    final expiry = _tokenExpiry(token);
    if (expiry == null || !expiry.isAfter(DateTime.now())) return false;
    final userId = user['user_id']?.toString();
    final tokenUserId = payload?['user_id']?.toString();
    final tokenRole = _role(payload);
    return userId != null &&
        userId.isNotEmpty &&
        (tokenUserId == null || tokenUserId == userId) &&
        (tokenRole == null || tokenRole == role);
  }

  /// `API_BASE_URL` takes priority, allowing release builds to supply their
  /// deployed API without changing source code.
  static String get baseUrl =>
      _configuredBaseUrl.isNotEmpty ? _configuredBaseUrl : _liveBaseUrl;

  static bool get usesNgrok =>
      Uri.tryParse(baseUrl)?.host.endsWith('.ngrok-free.dev') ?? false;

  static Future<Map<String, dynamic>> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
    Duration responseTimeout = const Duration(seconds: 8),
  ]) =>
      _request(method, path, body, responseTimeout, retryOnSocketFailure: true);

  static Future<Map<String, dynamic>> requestWithHeaders(
    String method,
    String path,
    Map<String, dynamic> body,
    Map<String, String> headers,
  ) => _request(
    method,
    path,
    body,
    const Duration(seconds: 8),
    retryOnSocketFailure: true,
    headers: headers,
  );

  static Future<Map<String, dynamic>> _request(
    String method,
    String path,
    Map<String, dynamic>? body,
    Duration responseTimeout, {
    required bool retryOnSocketFailure,
    Map<String, String> headers = const {},
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    final isAuthenticationRequest =
        path.startsWith('/api/auth/login') ||
        path.startsWith('/api/auth/signup') ||
        path == '/api/auth/forgot-password' ||
        path == '/api/auth/verify-forgot-password-otp' ||
        path == '/api/auth/reset-password';
    int? responseStatus;
    try {
      final token = isAuthenticationRequest ? null : await readToken();
      if (token != null && !await hasActiveSession()) {
        throw const ApiException(
          'Your session has expired. Please sign in again.',
          statusCode: 401,
        );
      }
      final request = await client
          .openUrl(method, Uri.parse('$baseUrl$path'))
          .timeout(const Duration(seconds: 12));
      request.headers.contentType = ContentType.json;
      headers.forEach((key, value) => request.headers.set(key, value));
      // Free ngrok tunnels otherwise return their HTML warning page instead
      // of the API response. This header is only sent for a tunnel URL.
      if (usesNgrok) {
        request.headers.set('ngrok-skip-browser-warning', '1');
      }
      if (token != null) request.headers.set('Authorization', 'Bearer $token');
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(responseTimeout);
      responseStatus = response.statusCode;
      final raw = await utf8.decoder.bind(response).join();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          'The server returned an unexpected response.',
          statusCode: responseStatus,
        );
      }
      final duplicateWithdrawal =
          path == '/api/creator/withdraw' && decoded['duplicate'] == true;
      if (token != null && response.statusCode == 401) {
        await handleSessionRejection(
          token,
          response.statusCode,
          decoded['message'],
        );
      }
      if (!duplicateWithdrawal &&
          (response.statusCode < 200 ||
              response.statusCode >= 300 ||
              decoded['status'] == false ||
              decoded['status'] == 'fail')) {
        throw ApiException(
          decoded['message']?.toString() ?? 'Request failed.',
          statusCode: response.statusCode,
        );
      }
      return decoded;
    } on SocketException {
      if (retryOnSocketFailure) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        return _request(
          method,
          path,
          body,
          responseTimeout,
          retryOnSocketFailure: false,
          headers: headers,
        );
      }
      throw const ApiException('Cannot connect to the backend.');
    } on HandshakeException {
      throw const ApiException('Could not establish a secure connection.');
    } on FormatException {
      throw ApiException(
        'The server returned invalid JSON.',
        statusCode: responseStatus,
      );
    } on HttpException {
      throw const ApiException('The server closed the connection.');
    } on TimeoutException {
      throw const ApiException('The backend did not respond in time.');
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> handleSessionRejection(
    String token,
    int statusCode,
    Object? message,
  ) async {
    if (statusCode == 401 && _isSessionRejection(message)) {
      await _expireSession(token);
    }
  }

  static bool _isSessionRejection(Object? value) {
    final message = value?.toString().trim().toLowerCase() ?? '';
    return message == 'unauthorized' ||
        message == 'unauthorised' ||
        RegExp(
          r'^(?:your )?(?:login )?session (?:has )?(?:expired|revoked)\b',
        ).hasMatch(message) ||
        message.contains('token') &&
            const [
              'invalid',
              'expired',
              'missing',
              'revoked',
            ].any(message.contains);
  }

  static Future<int> countryCodeId(String code) async {
    final result = await request('GET', '/api/admin/country-phone-codes');
    final codes = result['data'];
    if (codes is List) {
      for (final item in codes) {
        if (item is Map && item['country_code']?.toString() == code) {
          final id = item['id'];
          if (id is int) return id;
          final parsed = int.tryParse(id.toString());
          if (parsed != null) return parsed;
        }
      }
    }
    throw ApiException('Country code $code is not available on the backend.');
  }

  static Future<void> signup({
    required String name,
    required String email,
    required String password,
    required bool isCreator,
    required String phone,
    required String countryCode,
  }) async {
    final parts = name.trim().split(RegExp(r'\s+'));
    final codeId = phone.isEmpty ? null : await countryCodeId(countryCode);
    final result = await request('POST', '/api/auth/signup', {
      'name': name,
      'first_name': parts.first,
      'last_name': parts.length > 1 ? parts.sublist(1).join(' ') : '',
      'country_code_id': codeId,
      'mobile_number': phone.isEmpty ? null : phone,
      'email': email,
      'password': password,
      'rtype_id': isCreator ? 2 : 3,
    });
    await _saveAuthenticatedSession(result, isCreator: isCreator);
  }

  static Future<String> requestPasswordReset(String email) async {
    final result = await request('POST', '/api/auth/forgot-password', {
      'email': email.trim(),
    });
    final data = result['data'];
    final userId = data is Map ? data['user_id']?.toString() : null;
    if (userId == null || userId.isEmpty) {
      throw const ApiException('The server did not return a reset request.');
    }
    return userId;
  }

  /// Verifies the OTP and returns the short-lived token required by the
  /// current reset-password API.
  static Future<String> verifyPasswordResetOtp({
    required String userId,
    required String otp,
  }) async {
    final result = await request(
      'POST',
      '/api/auth/verify-forgot-password-otp',
      {'user_id': userId, 'otp': otp.trim()},
    );
    final data = result['data'];
    final resetToken = data is Map ? data['reset_token']?.toString() : null;
    if (resetToken == null || resetToken.isEmpty) {
      throw const ApiException(
        'The server did not return a password reset token.',
      );
    }
    return resetToken;
  }

  static Future<void> resetPassword({
    required String resetToken,
    required String password,
  }) => request('POST', '/api/auth/reset-password', {
    'reset_token': resetToken,
    'new_password': password,
  });

  static Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) => request('POST', '/api/auth/change-password', {
    'old_password': oldPassword,
    'new_password': newPassword,
  });

  static Future<void> login({
    required String login,
    required String password,
    required bool isCreator,
  }) async {
    final result = await request('POST', '/api/auth/login', {
      'login': login,
      'password': password,
    });
    await _saveAuthenticatedSession(result, isCreator: isCreator);
  }

  /// Persists the token and role returned by either login or signup. The
  /// signup endpoint already authenticates the newly-created account, so it
  /// must receive the same session handling as login.
  static Future<void> _saveAuthenticatedSession(
    Map<String, dynamic> result, {
    required bool isCreator,
  }) async {
    final data = result['data'];
    final token = data is Map ? data['token'] : null;
    if (token is! String || token.isEmpty) {
      throw const ApiException('The server response did not include a token.');
    }
    final user = data is Map ? data['user'] : null;
    if (user is! Map) {
      throw const ApiException('The server response did not include a user.');
    }
    final roleId = _role(user);
    if (roleId != (isCreator ? 2 : 3)) {
      throw ApiException(
        isCreator
            ? 'This account is not a Creator account.'
            : 'This account is not a Brand or Agency account.',
      );
    }
    if (!_matchesAccount(token, user, roleId!)) {
      throw const ApiException(
        'The server returned an invalid account session.',
      );
    }
    await _updateSession(
      () => _writeSession(token, {
        ...Map<String, dynamic>.from(user),
        'rtype_id': roleId,
      }),
    );
  }
}
