import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'auth_api.dart';

class CommentAutomationDraft {
  const CommentAutomationDraft({
    required this.name,
    required this.postId,
    required this.applyToAllPosts,
    required this.triggerType,
    required this.keywords,
    required this.dmMessage,
    required this.dmLink,
    required this.dmLinkTitle,
    required this.openingMessageEnabled,
    required this.openingMessageText,
    required this.openingMessageButtonText,
    required this.askToFollowEnabled,
    required this.followPromptText,
    required this.visitProfileButtonText,
    required this.imFollowingButtonText,
    required this.replyPublicly,
    required this.publicReplies,
    required this.instagramUsername,
    this.image,
  });

  final String name;
  final String? postId;
  final bool applyToAllPosts;
  final String triggerType;
  final List<String> keywords;
  final String dmMessage;
  final String dmLink;
  final String dmLinkTitle;
  final bool openingMessageEnabled;
  final String openingMessageText;
  final String openingMessageButtonText;
  final bool askToFollowEnabled;
  final String followPromptText;
  final String visitProfileButtonText;
  final String imFollowingButtonText;
  final bool replyPublicly;
  final List<String> publicReplies;
  final String instagramUsername;
  final File? image;

  Map<String, dynamic> toJson() {
    final trimmedName = name.trim();
    return {
      'name': trimmedName,
      // The backend handler accepts this legacy alias as well as `name`.
      'automation_name': trimmedName,
      if (!applyToAllPosts && postId != null) 'post_id': postId,
      'apply_to_all_posts': applyToAllPosts,
      'trigger_type': triggerType,
      'keywords': keywords,
      'dm_message': dmMessage,
      'dm_link': dmLink,
      'dm_link_title': dmLinkTitle,
      'opening_message_enabled': openingMessageEnabled,
      'opening_message_text': openingMessageText,
      'opening_message_button_text': openingMessageButtonText,
      'ask_to_follow_enabled': askToFollowEnabled,
      'follow_prompt_text': followPromptText,
      'reply_publicly': replyPublicly,
      'public_replies': publicReplies,
      'instagram_username': instagramUsername,
      'is_active': true,
    };
  }
}

/// Flutter-facing, Node-JWT-authenticated endpoints for comment automations.
/// Other automation types do not have routes in the current Flutter Swagger.
class AutomationApi {
  static const _configuredBaseUrl = String.fromEnvironment(
    'AUTOMATION_API_BASE_URL',
  );
  // Android emulator reaches the development machine through 10.0.2.2.
  // Override with --dart-define=AUTOMATION_API_BASE_URL=... when deploying.
  static const _defaultBaseUrl = 'http://10.0.2.2:1322';

  static String get baseUrl =>
      _configuredBaseUrl.isNotEmpty ? _configuredBaseUrl : _defaultBaseUrl;

  static Future<List<Map<String, dynamic>>> list({String? postId}) async {
    final query = postId == null || postId.isEmpty
        ? ''
        : '?post_id=${Uri.encodeQueryComponent(postId)}';
    final response = await _send('GET', '/api/flutter/automations/$query');
    final rows = response['automations'];
    if (rows is! List) {
      throw const ApiException(
        'The automation service returned an invalid list.',
      );
    }
    return rows
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> get(int id) async {
    final response = await _send('GET', '/api/flutter/automations/$id/');
    final automation = response['automation'];
    if (automation is! Map) {
      throw const ApiException('The automation service returned invalid data.');
    }
    return Map<String, dynamic>.from(automation);
  }

  static Future<Map<String, dynamic>> createComment(
    CommentAutomationDraft draft,
  ) async {
    if (draft.name.trim().isEmpty) {
      throw const ApiException('Enter a name for this automation.');
    }
    if (!draft.applyToAllPosts &&
        (draft.postId == null || draft.postId!.isEmpty)) {
      throw const ApiException('Select an Instagram post or reel.');
    }
    if (draft.triggerType == 'specific_keywords' && draft.keywords.isEmpty) {
      throw const ApiException('Add at least one comment keyword.');
    }
    if (draft.dmMessage.trim().isEmpty) {
      throw const ApiException('Enter the message to send by DM.');
    }

    final response = await _send(
      'POST',
      '/api/flutter/automations/',
      body: draft.toJson(),
      file: draft.image,
    );
    final automation = response['automation'];
    if (automation is! Map) {
      throw const ApiException('The automation service returned invalid data.');
    }
    return Map<String, dynamic>.from(automation);
  }

  static Future<Map<String, dynamic>> setActive(int id, bool active) async {
    final response = await _send(
      'PATCH',
      '/api/flutter/automations/$id/',
      body: {'is_active': active},
    );
    final automation = response['automation'];
    if (automation is! Map) {
      throw const ApiException('The automation service returned invalid data.');
    }
    return Map<String, dynamic>.from(automation);
  }

  static Future<void> delete(int id) async {
    await _send('DELETE', '/api/flutter/automations/$id/');
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    File? file,
  }) async {
    final token = await AuthApi.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Please log in again to manage automations.');
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client
          .openUrl(method, Uri.parse('$baseUrl$path'))
          .timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (Uri.tryParse(baseUrl)?.host.endsWith('.ngrok-free.dev') ?? false) {
        request.headers.set('ngrok-skip-browser-warning', '1');
      }

      if (body != null) {
        if (file == null) {
          request.headers.set(
            HttpHeaders.contentTypeHeader,
            'application/json; charset=utf-8',
          );
          final payload = utf8.encode(jsonEncode(body));
          request.contentLength = payload.length;
          request.add(payload);
        } else {
          final boundary = 'snaapii_${DateTime.now().microsecondsSinceEpoch}';
          request.headers.set(
            HttpHeaders.contentTypeHeader,
            'multipart/form-data; boundary=$boundary',
          );
          final payload = BytesBuilder(copy: false);
          for (final entry in body.entries) {
            final value = entry.value;
            if (value is List) {
              for (final item in value) {
                _writePart(payload, boundary, entry.key, item.toString());
              }
            } else {
              _writePart(payload, boundary, entry.key, value.toString());
            }
          }
          final filename = file.path.split(Platform.pathSeparator).last;
          payload.add(utf8.encode('--$boundary\r\n'));
          payload.add(
            utf8.encode(
              'Content-Disposition: form-data; name="image"; filename="$filename"\r\n',
            ),
          );
          payload.add(
            utf8.encode(
              'Content-Type: ${_imageContentType(filename)}\r\n\r\n',
            ),
          );
          payload.add(await file.readAsBytes());
          payload.add(utf8.encode('\r\n'));
          payload.add(utf8.encode('--$boundary--\r\n'));
          final bytes = payload.takeBytes();
          request.contentLength = bytes.length;
          request.add(bytes);
        }
      }

      final response = await request.close().timeout(
        const Duration(seconds: 35),
      );
      final raw = await response.transform(utf8.decoder).join();
      dynamic decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        throw ApiException(
          response.statusCode >= 200 && response.statusCode < 300
              ? 'The automation service returned an unexpected response.'
              : 'Automation request failed (${response.statusCode}).',
        );
      }
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException(
          'The automation service returned invalid data.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errors = decoded['errors'];
        final firstError = errors is Map && errors.isNotEmpty
            ? errors.values.first.toString()
            : null;
        throw ApiException(
          firstError ??
              decoded['message']?.toString() ??
              'Automation request failed.',
        );
      }
      return decoded;
    } on SocketException {
      throw const ApiException('Cannot connect to the automation service.');
    } on FileSystemException {
      throw const ApiException(
        'The selected image could not be read. Please choose it again.',
      );
    } on HandshakeException {
      throw const ApiException(
        'Could not establish a secure automation connection.',
      );
    } on FormatException {
      throw const ApiException('The automation service returned invalid JSON.');
    } on HttpException {
      throw const ApiException('The automation service closed the connection.');
    } on TimeoutException {
      throw const ApiException(
        'The automation service did not respond in time.',
      );
    } finally {
      client.close(force: true);
    }
  }

  static void _writePart(
    BytesBuilder payload,
    String boundary,
    String name,
    String value,
  ) {
    payload.add(utf8.encode('--$boundary\r\n'));
    payload.add(
      utf8.encode('Content-Disposition: form-data; name="$name"\r\n\r\n'),
    );
    payload.add(utf8.encode('$value\r\n'));
  }

  static String _imageContentType(String filename) {
    final extension = filename.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }
}
