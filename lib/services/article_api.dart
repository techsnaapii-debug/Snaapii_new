import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_api.dart';

class ArticleApi {
  static const _storage = FlutterSecureStorage();

  static Future<String?> _likeKey(int articleId) async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString().trim();
    if (userId == null || userId.isEmpty) return null;
    return 'article_like_${Uri.encodeComponent(userId)}_$articleId';
  }

  static Future<bool> likedOnThisDevice(int articleId) async {
    final key = await _likeKey(articleId);
    return key != null && await _storage.read(key: key) == 'true';
  }

  static Future<List<Map<String, dynamic>>> list() async {
    final articles = <Map<String, dynamic>>[];
    var page = 1;
    int totalPages;
    do {
      final response = await AuthApi.request(
        'GET',
        '/api/articles?page=$page&limit=100',
      );
      final data = response['data'];
      if (data is! List) {
        throw const ApiException(
          'The server returned an invalid article list.',
        );
      }
      articles.addAll(data.whereType<Map<String, dynamic>>());
      final pagination = response['pagination'];
      totalPages = pagination is Map
          ? int.tryParse('${pagination['totalPages']}') ?? page
          : page;
      page++;
    } while (page <= totalPages);
    return articles;
  }

  static Future<Map<String, dynamic>> details(int articleId) async {
    final response = await AuthApi.request('GET', '/api/articles/$articleId');
    final data = response['data'];
    if (data is! Map) {
      throw const ApiException('The server returned an invalid article.');
    }
    return Map<String, dynamic>.from(data);
  }

  static Future<bool> setLiked(int articleId, bool liked) async {
    final key = await _likeKey(articleId);
    final response = await AuthApi.request(
      liked ? 'POST' : 'DELETE',
      '/api/articles/$articleId/like',
    );
    final data = response['data'];
    final isLiked = data is Map && data['liked'] == true;
    if (key != null) {
      await _storage.write(key: key, value: isLiked.toString());
    }
    return isLiked;
  }

  static Future<int?> likeCount(int articleId) async {
    final response = await AuthApi.request(
      'GET',
      '/api/articles/$articleId/likes',
    );
    final data = response['data'];
    return data is Map
        ? int.tryParse(data['total_likes']?.toString() ?? '')
        : null;
  }

  static Future<void> submitFeedback(int articleId, bool helpful) =>
      AuthApi.request('POST', '/api/articles/$articleId/feedback', {
        'is_helpful': helpful,
      });
}
