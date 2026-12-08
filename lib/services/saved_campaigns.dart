import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_api.dart';

/// Local-only saved campaign IDs. The available backend snapshot has no
/// wishlist endpoint, so saved state is kept on this device per creator.
class SavedCampaigns {
  static const _storage = FlutterSecureStorage();

  static Future<String> _key() async {
    final user = await AuthApi.readUser();
    final userId = user?['user_id']?.toString();
    if (userId == null || userId.isEmpty) {
      throw const ApiException('Please log in again.');
    }
    return 'saved_campaign_ids_$userId';
  }

  static Future<Set<String>> all() async {
    final raw = await _storage.read(key: await _key());
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return decoded.map((id) => id.toString()).toSet();
    } on FormatException {
      return <String>{};
    }
  }

  static Future<bool> contains(Object campaignId) async =>
      (await all()).contains(campaignId.toString());

  static Future<bool> toggle(Object campaignId) async {
    final key = await _key();
    final raw = await _storage.read(key: key);
    final ids = <String>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) ids.addAll(decoded.map((id) => id.toString()));
      } on FormatException {
        // Replace a malformed local value with the next valid write.
      }
    }
    final id = campaignId.toString();
    final isSaved = !ids.remove(id);
    if (isSaved) ids.add(id);
    await _storage.write(key: key, value: jsonEncode(ids.toList()));
    return isSaved;
  }
}
