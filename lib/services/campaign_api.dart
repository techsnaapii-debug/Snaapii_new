import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'auth_api.dart';
import '../models/campaign_draft.dart';

class CampaignApi {
  static Future<Map<String, dynamic>> saveDraft(CampaignDraft draft) {
    if (draft.name.trim().isEmpty ||
        draft.deadline.trim().isEmpty ||
        draft.creatorCount <= 0 ||
        draft.budgetPerInfluencer <= 0) {
      throw const ApiException('Complete the required campaign details first.');
    }
    return create(draft, status: 'draft');
  }

  static String _apiDate(String value) {
    final trimmed = value.trim();
    final isoDate = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})(?:$|[T ])',
    ).firstMatch(trimmed);
    if (isoDate != null) {
      final date = DateTime.tryParse(
        '${isoDate.group(1)}-${isoDate.group(2)}-${isoDate.group(3)}',
      );
      if (date != null &&
          date.year.toString().padLeft(4, '0') == isoDate.group(1) &&
          date.month.toString().padLeft(2, '0') == isoDate.group(2) &&
          date.day.toString().padLeft(2, '0') == isoDate.group(3)) {
        return '${isoDate.group(1)}-${isoDate.group(2)}-${isoDate.group(3)}';
      }
    }
    final direct = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (direct.hasMatch(trimmed)) return trimmed;
    final match = RegExp(
      r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$',
    ).firstMatch(trimmed);
    if (match == null) return value;
    const months = {
      'january': 1,
      'february': 2,
      'march': 3,
      'april': 4,
      'may': 5,
      'june': 6,
      'july': 7,
      'august': 8,
      'september': 9,
      'october': 10,
      'november': 11,
      'december': 12,
    };
    final month = months[match.group(2)!.toLowerCase()];
    if (month == null) return value;
    return '${match.group(3)}-${month.toString().padLeft(2, '0')}-${match.group(1)!.padLeft(2, '0')}';
  }

  static Future<Map<String, dynamic>> create(
    CampaignDraft draft, {
    required String status,
  }) async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString();
    if (userId == null || userId.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    final payload = <String, dynamic>{
      'action': draft.id == null ? 'ADD' : 'UPDATE',
      if (draft.id != null) 'id': draft.id,
      'user_id': userId,
      'campaign_name': draft.name,
      'influencer_category': draft.category,
      'deadline': _apiDate(draft.deadline),
      'minimum_followers': draft.minimumFollowers,
      'number_of_influencers': draft.creatorCount,
      'reels': draft.reels,
      'stories': draft.stories,
      'posts': draft.posts,
      'budget_per_influencer': draft.budgetPerInfluencer,
      'status': status,
      'description': draft.description,
      if (draft.state.isNotEmpty) 'state': draft.state,
      if (draft.city.isNotEmpty) 'city': draft.city,
    };
    final files = {
      if (draft.image != null) 'campaign_image': draft.image!,
      if (draft.video != null) 'sample_video': draft.video!,
    };
    final response = files.isEmpty
        ? await AuthApi.request('POST', '/api/admin/campaign', payload)
        : await _upload(payload, files);
    final data = response['data'];
    return {
      if (draft.id != null) 'id': draft.id,
      if (data is Map) ...Map<String, dynamic>.from(data),
    };
  }

  static Future<Map<String, dynamic>> _upload(
    Map<String, dynamic> payload,
    Map<String, File> files,
  ) async {
    final token = await AuthApi.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('${AuthApi.baseUrl}/api/admin/campaign'),
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..fields.addAll(
            payload.map((key, value) => MapEntry(key, value.toString())),
          );
    if (AuthApi.usesNgrok) request.headers['ngrok-skip-browser-warning'] = '1';
    const types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'avif': 'image/avif',
      'heic': 'image/heic',
      'heif': 'image/heif',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
      'm4v': 'video/x-m4v',
      '3gp': 'video/3gpp',
    };
    final client = http.Client();
    try {
      for (final entry in files.entries) {
        final name = entry.value.uri.pathSegments.last;
        final type = types[name.split('.').last.toLowerCase()];
        final expected = entry.key == 'campaign_image' ? 'image/' : 'video/';
        if (type == null || !type.startsWith(expected)) {
          throw ApiException('Unsupported campaign file format: $name.');
        }
        request.files.add(
          await http.MultipartFile.fromPath(
            entry.key,
            entry.value.path,
            contentType: MediaType.parse(type),
          ),
        );
      }
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(minutes: 3));
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) {
        throw const ApiException(
          'The server returned an unexpected upload response.',
        );
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          body['status'] == 'fail' ||
          body['status'] == 'error' ||
          body['status'] == false) {
        throw ApiException(
          body['message']?.toString() ?? 'Campaign media upload failed.',
          statusCode: response.statusCode,
        );
      }
      return body;
    } on FileSystemException {
      throw const ApiException(
        'Could not read the selected media. Choose the files again.',
      );
    } on TimeoutException {
      throw const ApiException(
        'The upload timed out. Check My Campaign before trying again.',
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

  static Future<Map<String, dynamic>> createPaymentOrder(
    Object campaignId,
  ) async {
    final response = await AuthApi.request(
      'POST',
      '/api/admin/campaign/${Uri.encodeComponent(campaignId.toString())}/payment',
    );
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  static Future<Map<String, dynamic>> getById(Object campaignId) async {
    final response = await AuthApi.request('POST', '/api/admin/campaign', {
      'action': 'GET',
      'id': campaignId,
    });
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  static Future<String?> paymentStatus(
    Object campaignId, {
    bool poll = false,
  }) async {
    final attempts = poll ? 4 : 1;
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        final details = await getById(campaignId);
        final returnedId = details['id'] ?? details['campaign_id'];
        if (returnedId?.toString() != campaignId.toString()) {
          throw const ApiException('The backend did not return this campaign.');
        }
        final status = _paymentStatus(details);
        if (attempt + 1 == attempts ||
            const {
              'SUCCESS',
              'PAID',
              'COMPLETED',
              'FAILED',
              'CANCELLED',
              'CANCELED',
            }.contains(status)) {
          return status;
        }
      } on ApiException catch (error) {
        final code = error.statusCode;
        final clientError =
            code != null &&
            code >= 400 &&
            code < 500 &&
            code != 408 &&
            code != 429;
        if (clientError || attempt + 1 == attempts) rethrow;
      }
      await Future<void>.delayed(Duration(seconds: attempt + 1));
    }
    return null;
  }

  static String? _paymentStatus(Map details) {
    for (final field in const [
      'payment_status',
      'paymentStatus',
      'campaign_payment_status',
    ]) {
      final value = details[field];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim().toUpperCase();
      }
    }
    for (final field in const ['payment', 'data']) {
      final nested = details[field];
      if (nested is Map) {
        final status = _paymentStatus(nested);
        if (status != null) return status;
      }
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> rateCard() async {
    final response = await AuthApi.request(
      'GET',
      '/api/admin/campaign/rate-card',
    );
    final data = response['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> mine({String? status}) async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString();
    if (userId == null || userId.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    final response = await AuthApi.request('POST', '/api/admin/campaign', {
      'action': 'GET',
      'user_id': userId,
      ...status == null ? const {} : {'status': status},
    });
    final data = response['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}
