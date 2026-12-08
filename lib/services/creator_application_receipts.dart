import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_api.dart';

class CreatorApplicationReceipts {
  static const _storage = FlutterSecureStorage();

  static Future<String?> prefix() async {
    final user = await AuthApi.readUser();
    final id = user?['user_id']?.toString();
    return id == null || id.isEmpty ? null : 'campaign_application_${id}_';
  }

  static Future<Map<int, Map<String, dynamic>>> all() async {
    final keyPrefix = await prefix();
    if (keyPrefix == null) return {};
    final receipts = <int, Map<String, dynamic>>{};
    for (final entry in (await _storage.readAll()).entries) {
      if (!entry.key.startsWith(keyPrefix)) continue;
      final id = int.tryParse(entry.key.substring(keyPrefix.length));
      if (id == null || id <= 0) continue;
      if (entry.value == 'submitted') {
        receipts[id] = {'campaign_id': id};
        continue;
      }
      try {
        final value = jsonDecode(entry.value);
        if (value is Map<String, dynamic>) receipts[id] = value;
      } on FormatException {
        // Other receipts can still be shown.
      }
    }
    return receipts;
  }

  static Future<bool> contains(String key) async =>
      (await _storage.read(key: key)) != null;

  static Future<void> save(String key, Map<String, dynamic> campaign) =>
      _storage.write(
        key: key,
        value: jsonEncode({
          for (final field in const [
            'campaign_name',
            'brand_name',
            'campaign_code',
            'campaign_image',
            'deadline',
            'reels',
            'stories',
            'posts',
            'applications_count',
          ])
            if (campaign[field] != null) field: campaign[field],
          'application_status': 'pending',
        }),
      );
}
