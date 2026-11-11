import 'auth_api.dart';
import '../models/campaign_draft.dart';

class CampaignApi {
  static String _apiDate(String value) {
    final direct = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (direct.hasMatch(value)) return value;
    final match = RegExp(
      r'^(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})$',
    ).firstMatch(value.trim());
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

  static Future<Map<String, dynamic>> create(CampaignDraft draft) async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString();
    if (userId == null || userId.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    final response = await AuthApi.request('POST', '/api/admin/campaign', {
      'action': 'ADD',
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
      'description': draft.description,
      if (draft.state.isNotEmpty) 'state': draft.state,
      if (draft.city.isNotEmpty) 'city': draft.city,
    });
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : const {};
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
