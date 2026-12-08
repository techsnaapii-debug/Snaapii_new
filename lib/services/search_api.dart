import 'auth_api.dart';

class SearchApi {
  static Future<List<Map<String, dynamic>>> campaigns(String query) =>
      _search('/api/search/campaigns', query);

  static Future<List<Map<String, dynamic>>> brands(String query) =>
      _search('/api/search/brands', query);

  static Future<Map<String, dynamic>> brandById(
    String userId, {
    required String name,
  }) async {
    if (userId.isEmpty || name.trim().isEmpty) return const {};
    for (final brand in await brands(name)) {
      final id = brand['brand_user_id'] ?? brand['user_id'] ?? brand['id'];
      if (id?.toString() == userId) return brand;
    }
    return const {};
  }

  static Future<List<Map<String, dynamic>>> _search(
    String path,
    String query,
  ) async {
    final uri = Uri(path: path, queryParameters: {'search': query.trim()});
    final result = await AuthApi.request('GET', uri.toString());
    final data = result['data'];
    if (data is! List) {
      throw const ApiException('The server returned invalid search results.');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }
}
