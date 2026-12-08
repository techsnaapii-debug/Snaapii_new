import 'dart:io';

import 'auth_api.dart';

class HomeApi {
  /// Ask Instagram's CDN for a broadly supported image format instead of an
  /// AVIF variant that some Android Flutter decoders cannot render.
  static const instagramImageHeaders = <String, String>{
    'Accept': 'image/jpeg,image/png,image/*;q=0.8,*/*;q=0.5',
    // Instagram's CDN can return AVIF to Flutter's default client even when
    // the URL has a .jpg suffix. Use a conservative browser profile so the
    // CDN returns the JPEG representation Android can render reliably.
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/79.0 Safari/537.36',
  };

  static Future<List<Map<String, dynamic>>> _list(String path) async {
    final result = await AuthApi.request('GET', path);
    final data = result['data'];
    if (data is! List) {
      throw const ApiException('The server returned an unexpected response.');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  static Future<List<Map<String, dynamic>>> banners() async {
    final response = await AuthApi.request('GET', '/api/banners');
    final data = response['data'];
    if (data is! List) {
      throw const ApiException('The server returned an invalid banner list.');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  /// Published trending audios available to the signed-in Creator.
  static Future<List<Map<String, dynamic>>> trendingAudios() =>
      _list('/api/trending-audios');

  static Future<List<Map<String, dynamic>>> videos(String audience) async {
    final requestedAudience = audience.trim().toLowerCase();
    final path = Uri(
      path: '/api/videos',
      queryParameters: {'audience': requestedAudience},
    ).toString();
    final response = await AuthApi.request('GET', path);
    final data = response['data'];
    if (data is! List) {
      throw const ApiException('The server returned an unexpected video list.');
    }
    return data.whereType<Map<String, dynamic>>().where((item) {
      final status = item['status']?.toString().trim().toLowerCase();
      final videoAudience = item['audience']?.toString().trim().toLowerCase();
      return status == 'published' &&
          (videoAudience == requestedAudience || videoAudience == 'both');
    }).toList();
  }

  static Future<List<Map<String, dynamic>>> creatorCampaigns() async {
    final token = await AuthApi.readToken();
    if (token == null) throw const ApiException('Please log in again.');
    final user = await AuthApi.readUser();
    final creatorId = user?['user_id']?.toString();
    if (creatorId == null || creatorId.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    final query = Uri(queryParameters: {'creator_user_id': creatorId}).query;
    final campaigns = await _list('/api/collab/campaigns?$query');
    return campaigns.where((campaign) {
      final status = campaign['status']?.toString().trim().toLowerCase();
      return status == 'approved' || status == 'published';
    }).toList();
  }

  /// Instagram posts/reels belonging to the currently signed-in Creator.
  /// This deliberately uses the existing Node endpoint; no automation data is
  /// created or stored from the app.
  static Future<List<Map<String, dynamic>>> creatorInstagramMedia() async {
    final result = await AuthApi.request('GET', '/api/instagram/media');
    final data = result['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Complete Instagram data for the signed-in Creator, including live
  /// profile statistics and media. The server returns an error when no
  /// Instagram Business account has been connected yet.
  static Future<Map<String, dynamic>> creatorInstagramProfile() async {
    final result = await AuthApi.request('GET', '/api/instagram/profile-full');
    final data = result['data'];
    if (data is! Map) {
      throw const ApiException(
        'The server returned an invalid Instagram profile.',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  static String? campaignImageUrl(Object? value) => mediaImageUrl(value);

  static String? mediaImageUrl(Object? value) {
    final url = mediaUrl(value);
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null ||
        uri.host != 'res.cloudinary.com' ||
        !uri.path.toLowerCase().endsWith('.avif')) {
      return url;
    }
    final parts = uri.pathSegments;
    if (parts.length < 4 ||
        parts[1] != 'image' ||
        parts[2] != 'upload' ||
        parts[3].startsWith('s--')) {
      return url;
    }
    return uri
        .replace(pathSegments: [...parts.take(3), 'f_jpg', ...parts.skip(3)])
        .toString();
  }

  static String? mediaUrl(Object? path) {
    final value = path?.toString().trim();
    if (value == null || value.isEmpty || value == 'null') return null;
    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    if (uri.hasScheme) {
      if (!uri.isScheme('http') && !uri.isScheme('https')) return null;
      if (uri.host == 'localhost' || uri.host == '127.0.0.1') {
        final apiUri = Uri.parse(AuthApi.baseUrl);
        // Some records created during local development contain a localhost
        // media URL. When the app targets a deployed API, serve that same
        // path from the deployed host instead of trying the device's port
        // 3000. Keep the emulator mapping only for a local API build.
        if (apiUri.host != 'localhost' && apiUri.host != '127.0.0.1') {
          return uri
              .replace(
                scheme: apiUri.scheme,
                host: apiUri.host,
                port: apiUri.hasPort ? apiUri.port : null,
              )
              .toString();
        }
        if (Platform.isAndroid) {
          return uri.replace(host: '10.0.2.2').toString();
        }
      }
      return value;
    }
    return '${AuthApi.baseUrl}/${value.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '')}';
  }
}
