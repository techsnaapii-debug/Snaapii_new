import 'auth_api.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class WalletApi {
  static const _selectedPayoutAccountKey = 'selected_payout_account_id';
  static const _storage = FlutterSecureStorage();
  static Future<Map<String, dynamic>> _currentUser(int roleId) async {
    final user = await AuthApi.readUser();
    if (user == null || user['user_id'] == null) {
      throw const ApiException('Please log in again.');
    }
    if (int.tryParse(
          (user['rtype_id'] ?? user['usertype_id'])?.toString() ?? '',
        ) !=
        roleId) {
      throw const ApiException('This account cannot access this wallet.');
    }
    return user;
  }

  static Future<Map<String, dynamic>> brandWallet() async {
    final user = await _currentUser(3);
    final result = await AuthApi.request(
      'GET',
      '/api/brand-wallet?brand_user_id=${Uri.encodeQueryComponent(user['user_id'].toString())}',
    );
    final data = result['data'];
    if (data is! Map) {
      throw const ApiException('The server returned an invalid wallet.');
    }
    return Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>> creatorWallet() async {
    await _currentUser(2);
    final result = await AuthApi.request('GET', '/api/collab/wallet');
    final data = result['data'];
    if (data is! Map) {
      throw const ApiException('The server returned an invalid wallet.');
    }
    return Map<String, dynamic>.from(data);
  }

  static Future<List<Map<String, dynamic>>> withdrawalHistory() async {
    await _currentUser(2);
    final result = await AuthApi.request('GET', '/api/creator/withdrawals');
    final data = result['data'];
    final records = data is List
        ? data
        : data is Map && data['withdrawals'] is List
        ? data['withdrawals'] as List
        : const <dynamic>[];
    return records
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> payoutAccounts() async {
    await _currentUser(2);
    final result = await AuthApi.request('GET', '/api/creator/payout-accounts');
    final data = result['data'];
    final records = data is List
        ? data
        : data is Map && data['accounts'] is List
        ? data['accounts'] as List
        : const <dynamic>[];
    return records
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<Map<String, dynamic>> addBankAccount({
    required String accountNumber,
    required String ifsc,
    required String holderName,
  }) async {
    await _currentUser(2);
    final result =
        await AuthApi.request('POST', '/api/creator/payout-account', {
          'account_type': 'bank',
          'bank_account_number': accountNumber,
          'bank_ifsc': ifsc,
          'account_holder_name': holderName,
        });
    return _dataMap(result);
  }

  static Future<Map<String, dynamic>> addUpiAccount(String upiId) async {
    await _currentUser(2);
    final result = await AuthApi.request(
      'POST',
      '/api/creator/payout-account',
      {'account_type': 'upi', 'upi_id': upiId},
    );
    return _dataMap(result);
  }

  static Future<Map<String, dynamic>> withdraw({
    required num amount,
    required int payoutAccountId,
  }) async {
    final user = await _currentUser(2);
    final fingerprint = '${user['user_id']}:$amount:$payoutAccountId';
    const storageKey = 'pending_withdrawal_request';
    final saved = await _storage.read(key: storageKey);
    Map<String, dynamic>? pending;
    if (saved != null) {
      try {
        pending = jsonDecode(saved) as Map<String, dynamic>;
      } on FormatException {
        pending = null;
      }
    }
    final key = pending?['fingerprint'] == fingerprint
        ? pending!['key'] as String
        : const Uuid().v4();
    await _storage.write(
      key: storageKey,
      value: jsonEncode({'fingerprint': fingerprint, 'key': key}),
    );
    final result = await AuthApi.requestWithHeaders(
      'POST',
      '/api/creator/withdraw',
      {'amount': amount, 'payout_account_id': payoutAccountId},
      {'Idempotency-Key': key},
    );
    // A received result completes this attempt, including duplicate results.
    // Exceptions leave the key intact so ambiguous retries cannot pay twice.
    await _storage.delete(key: storageKey);
    return result;
  }

  static Future<void> removePayoutAccount(int payoutAccountId) async {
    await _currentUser(2);
    await AuthApi.request('DELETE', '/api/creator/payout-account', {
      'payout_account_id': payoutAccountId,
    });
    final selected = await selectedPayoutAccountId();
    if (selected == payoutAccountId) {
      await _storage.delete(key: _selectedPayoutAccountKey);
    }
  }

  static Future<void> selectPayoutAccount(int payoutAccountId) => _storage
      .write(key: _selectedPayoutAccountKey, value: payoutAccountId.toString());

  static Future<int?> selectedPayoutAccountId() async =>
      int.tryParse(await _storage.read(key: _selectedPayoutAccountKey) ?? '');

  static Future<Map<String, dynamic>> createBrandTopUp(num amount) async {
    final user = await _currentUser(3);
    final result = await AuthApi.request(
      'POST',
      '/api/brand-wallet/add-money',
      {'brand_user_id': user['user_id'], 'amount': amount},
    );
    return _dataMap(result);
  }

  static Future<Map<String, dynamic>> verifyBrandTopUp(
    String paymentOrderId,
  ) async {
    await _currentUser(3);
    final result = await AuthApi.request(
      'POST',
      '/api/brand-wallet/verify-payment',
      {'payment_order_id': paymentOrderId, 'order_id': paymentOrderId},
    );
    return _dataMap(result);
  }

  static Map<String, dynamic> _dataMap(Map<String, dynamic> response) {
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }
}
