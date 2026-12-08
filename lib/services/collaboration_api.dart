import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'auth_api.dart';

class CollaborationApi {
  static const _chatPageSize = 100;
  static const _storage = FlutterSecureStorage();
  static Future<void>? _chatReadWrite;

  static Future<List<Map<String, dynamic>>> deals({
    bool includeUnreadCounts = false,
    int? campaignId,
  }) async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString();
    final roleId = int.tryParse(
      (user?['rtype_id'] ?? user?['usertype_id'])?.toString() ?? '',
    );
    if (userId == null || userId.isEmpty || (roleId != 2 && roleId != 3)) {
      throw const ApiException('Please log in again.');
    }
    final response = await AuthApi.request('GET', '/api/collab/deals');
    final deals = _list(response['data']);
    if (!includeUnreadCounts) return deals;

    final ownFlag = roleId == 2 ? 'is_creator_signed' : 'is_brand_signed';
    final partnerField = roleId == 2 ? 'brand_user_id' : 'creator_user_id';
    final pending = deals.where((deal) {
      return deal['unread_count'] == null &&
          agreementFlag(deal[ownFlag]) == true &&
          (campaignId == null ||
              _positiveInt(deal['campaign_id']) == campaignId);
    }).iterator;
    Future<void> fillCounts() async {
      while (pending.moveNext()) {
        final deal = pending.current;
        final dealId = _positiveInt(deal['deal_id'] ?? deal['id']);
        final partnerId = deal[partnerField]?.toString();
        if (dealId == null || partnerId == null || partnerId.isEmpty) continue;
        try {
          deal['unread_count'] = await _unreadCount(dealId, userId, partnerId);
        } on ApiException {
          // Keep the inbox usable if a conversation's history is unavailable.
        }
      }
    }

    await Future.wait([fillCounts(), fillCounts(), fillCounts()]);
    return deals;
  }

  static Future<Map<String, dynamic>> deal(int dealId) async {
    final response = await AuthApi.request('GET', '/api/collab/deal/$dealId');
    return _map(response['data'], 'deal details');
  }

  static Future<List<Map<String, dynamic>>> messages(
    int dealId, {
    int offset = 0,
  }) async {
    final response = await AuthApi.request(
      'GET',
      '/api/collab/chat/$dealId?offset=$offset&limit=$_chatPageSize',
    );
    return _list(response['data']);
  }

  static String _readKey(String userId, int dealId) =>
      'chat_seen_${Uri.encodeComponent(AuthApi.baseUrl)}_${Uri.encodeComponent(userId)}_$dealId';

  static int? _positiveInt(Object? value) {
    final parsed = int.tryParse(value?.toString() ?? '');
    return parsed != null && parsed > 0 ? parsed : null;
  }

  static Future<int?> _unreadCount(
    int dealId,
    String userId,
    String partnerId,
  ) async {
    final lastSeen = await _readChatPosition(_readKey(userId, dealId));
    final scanned = <int>{};
    var unread = 0;
    for (var offset = 0; ; offset += _chatPageSize) {
      final page = await messages(dealId, offset: offset);
      var hasNewIds = false;
      for (final message in page) {
        final id = _positiveInt(message['id']);
        if (id == null || !scanned.add(id)) continue;
        hasNewIds = true;
        if (id > lastSeen &&
            _positiveInt(message['deal_id']) == dealId &&
            message['sender_id']?.toString() == partnerId &&
            agreementFlag(message['is_read']) == false) {
          unread++;
        }
      }
      if (page.length < _chatPageSize) return unread;
      if (!hasNewIds) return null;
    }
  }

  static Future<int> _readChatPosition(String key) async {
    try {
      return int.tryParse(await _storage.read(key: key) ?? '') ?? 0;
    } on PlatformException {
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  static Future<void> rememberChatViewed(
    int dealId,
    String? viewerId,
    List<Map<String, dynamic>> messages,
  ) async {
    if (viewerId == null || messages.isEmpty) return;
    final lastSeen = messages
        .map((message) => _positiveInt(message['id']) ?? 0)
        .fold(0, (latest, id) => id > latest ? id : latest);
    final key = _readKey(viewerId, dealId);
    final write = (_chatReadWrite ?? Future<void>.value()).then((_) async {
      try {
        if (lastSeen > await _readChatPosition(key)) {
          await _storage.write(key: key, value: '$lastSeen');
        }
      } on PlatformException {
        // Reading messages can continue if local storage is unavailable.
      } on MissingPluginException {
        // Local storage is optional for displaying the conversation.
      }
    });
    _chatReadWrite = write;
    try {
      await write;
    } finally {
      if (identical(_chatReadWrite, write)) _chatReadWrite = null;
    }
  }

  static Future<void> sendMessage(int dealId, String content) =>
      AuthApi.request('POST', '/api/collab/chat/$dealId', {'content': content});

  static Future<void> sendMedia({
    required int dealId,
    required String filename,
    required String mimeType,
    required Stream<List<int>> stream,
    required int length,
  }) async {
    final token = await AuthApi.readToken();
    if (token == null || !await AuthApi.hasActiveSession()) {
      throw const ApiException('Please log in again.');
    }
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('${AuthApi.baseUrl}/api/collab/chat/$dealId/media'),
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..files.add(
            http.MultipartFile(
              'file',
              stream,
              length,
              filename: filename,
              contentType: MediaType.parse(mimeType),
            ),
          );
    if (AuthApi.usesNgrok) request.headers['ngrok-skip-browser-warning'] = '1';
    final client = http.Client();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 90));
      final data = jsonDecode(response.body);
      if (response.statusCode == 401) {
        await AuthApi.handleSessionRejection(
          token,
          response.statusCode,
          data is Map ? data['message'] : null,
        );
      }
      if (data is! Map ||
          response.statusCode < 200 ||
          response.statusCode >= 300 ||
          data['status'] == 'fail' ||
          data['status'] == 'error' ||
          data['status'] == false) {
        throw ApiException(
          data is Map
              ? data['message']?.toString() ?? 'Could not send the attachment.'
              : 'Could not send the attachment.',
          statusCode: response.statusCode,
        );
      }
    } on TimeoutException {
      throw const ApiException(
        'The upload timed out. Refresh before sending it again.',
      );
    } on http.ClientException {
      throw const ApiException('Could not connect to the backend.');
    } on FormatException {
      throw const ApiException(
        'The server returned an invalid upload response.',
      );
    } finally {
      client.close();
    }
  }

  static Future<Map<String, dynamic>> agreement(int dealId) async {
    final response = await AuthApi.request(
      'GET',
      '/api/collab/agreement/$dealId',
    );
    final data = _map(response['data'], 'agreement');
    if (int.tryParse(data['deal_id']?.toString() ?? '') != dealId) {
      throw const ApiException(
        'This agreement does not match the conversation.',
      );
    }
    final agreement = data['agreement'];
    return {
      ...data,
      for (final field in const ['is_signed', 'brand_agreed', 'creator_agreed'])
        field:
            ?(data[field] ??
            (agreement is Map ? agreement[field] : null) ??
            response[field]),
    };
  }

  static bool? agreementSigned(
    Map<String, dynamic> data, {
    required bool isCreator,
  }) {
    final own = data[isCreator ? 'creator_agreed' : 'brand_agreed'];
    return agreementFlag(own) ??
        agreementFlag(data['is_signed']) ??
        (_agreementHasStatus(data, const {'agreed'}) ? true : null);
  }

  static bool? agreementFlag(Object? value) =>
      switch (value?.toString().trim().toLowerCase()) {
        'true' || '1' => true,
        'false' || '0' => false,
        _ => null,
      };

  static bool agreementClosed(Map<String, dynamic> data) =>
      _agreementHasStatus(data, const {
        'agreed',
        'declined',
        'rejected',
        'completed',
        'cancelled',
        'canceled',
      });

  static bool _agreementHasStatus(
    Map<String, dynamic> data,
    Set<String> statuses,
  ) => const [
    'agreement_status',
    'status',
    'deal_status',
  ].any((key) => statuses.contains(data[key]?.toString().trim().toLowerCase()));

  static Future<String?> sendAgreementOtp(int dealId) async {
    final response = await _agreementOtpRequest(dealId, 'send-otp');
    final data = response['data'];
    final mobile = data is Map
        ? data['mobile_number']?.toString().trim()
        : null;
    return mobile == null || mobile.isEmpty ? null : mobile;
  }

  static Future<Map<String, dynamic>> verifyAgreementOtp(
    int dealId,
    String otp,
  ) async {
    final response = await _agreementOtpRequest(dealId, 'verify-otp', {
      'otp': otp,
    });
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  static Future<Map<String, dynamic>> _agreementOtpRequest(
    int dealId,
    String action, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      return await AuthApi.request(
        'POST',
        '/api/collab/agreement/$dealId/$action',
        body,
      );
    } on ApiException catch (error) {
      if (!error.message.toLowerCase().contains('userrole is not defined')) {
        rethrow;
      }
      throw ApiException(
        'Agreement verification is temporarily unavailable. The server could not identify your role for this agreement.',
        statusCode: error.statusCode,
      );
    }
  }

  static Future<void> declineAgreement(int dealId) => AuthApi.request(
    'POST',
    '/api/collab/agreement/$dealId/respond',
    {'action': 'decline'},
  );

  static Future<void> applyToCampaign({required int campaignId}) async {
    final response = await AuthApi.request('POST', '/api/collab/apply', {
      'campaign_id': campaignId,
    });
    final application = _map(response['data'] ?? response, 'application');
    if (application['application_id'] == null ||
        applicationStatus(application) != 'pending') {
      throw const ApiException(
        'The server did not confirm a pending application.',
      );
    }
  }

  static String applicationStatus(Map<String, dynamic> application) =>
      (application['status'] ?? '').toString().trim().toLowerCase();

  static Future<List<Map<String, dynamic>>> applications({
    int? campaignId,
  }) async {
    final uri = Uri(
      path: '/api/collab/applications',
      queryParameters: {
        if (campaignId != null) 'campaign_id': '$campaignId',
        'status': 'all',
      },
    );
    final response = await AuthApi.request('GET', uri.toString());
    final data = response['data'];
    if (data is! List) {
      throw const ApiException(
        'The server returned an invalid application list.',
      );
    }
    final applications = _list(data);
    if (campaignId == null) return applications;
    return applications
        .where(
          (application) =>
              int.tryParse('${application['campaign_id']}') == campaignId,
        )
        .toList();
  }

  static Future<Map<String, dynamic>> respondToApplication({
    required int applicationId,
    required bool approve,
  }) async {
    final response = await AuthApi.request(
      'POST',
      '/api/collab/applications/$applicationId/respond',
      {'action': approve ? 'approve' : 'reject'},
    );
    final application = _map(
      response['data'] ?? response,
      'application response',
    );
    if (int.tryParse('${application['application_id']}') != applicationId) {
      throw const ApiException(
        'The server did not confirm the selected application.',
      );
    }
    if (applicationStatus(application) != (approve ? 'approved' : 'rejected')) {
      throw const ApiException(
        'The server did not confirm the application status.',
      );
    }
    if (approve && (int.tryParse('${application['deal_id']}') ?? 0) <= 0) {
      throw const ApiException(
        'The server did not return a collaboration deal.',
      );
    }
    return application;
  }

  static Future<void> makeOffer({
    required int dealId,
    required num amount,
    String? message,
  }) => AuthApi.request('POST', '/api/collab/offer', {
    'deal_id': dealId,
    'amount': amount,
    if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
  });

  static Future<void> acceptOffer(int dealId) =>
      AuthApi.request('POST', '/api/collab/accept', {'deal_id': dealId});

  static Future<Map<String, dynamic>> initiatePayment(int dealId) async {
    final response = await AuthApi.request(
      'POST',
      '/api/collab/payment/initiate',
      {'deal_id': dealId},
    );
    return _map(response['data'], 'payment order');
  }

  static Future<Map<String, dynamic>> verifyPayment({
    required int dealId,
    required String orderId,
  }) async {
    final response = await AuthApi.request(
      'POST',
      '/api/collab/payment/verify',
      {'deal_id': dealId, 'cf_order_id': orderId},
    );
    return _map(response['data'], 'payment verification');
  }

  static Future<void> submitLinks(int dealId, List<String> links) =>
      AuthApi.request('POST', '/api/collab/links/$dealId', {'links': links});

  static Future<void> approveLinks(int dealId) =>
      AuthApi.request('POST', '/api/collab/approve/$dealId');

  static Future<void> disapproveLinks(int dealId, {String? reason}) =>
      AuthApi.request('POST', '/api/collab/disapprove/$dealId', {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

  static List<Map<String, dynamic>> _list(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, dynamic> _map(Object? value, String name) {
    if (value is! Map) {
      throw ApiException('The server returned invalid $name.');
    }
    return Map<String, dynamic>.from(value);
  }
}
