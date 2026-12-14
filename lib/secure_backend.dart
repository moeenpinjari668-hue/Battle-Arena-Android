import 'dart:convert';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Security-sensitive writes are executed by the authenticated Cloudflare Worker.
/// This client deliberately contains no direct Firestore wallet mutation logic.
class SecureBackend {
  SecureBackend._();
  static final SecureBackend instance = SecureBackend._();

  static const String _workerBaseUrl = 'https://battle-arena-backend.moeenpinjari668.workers.dev';

  String newOperationId(String prefix) {
    final random = math.Random.secure();
    final suffix = List<int>.generate(18, (_) => random.nextInt(256))
        .map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_$suffix';
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again and retry.');
    final idToken = await user.getIdToken(true);
    final response = await http.post(
      Uri.parse('$_workerBaseUrl/v1/$name'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $idToken',
      },
      body: jsonEncode(data),
    ).timeout(const Duration(seconds: 120));
    Map<String, dynamic> payload = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) payload = decoded;
    } catch (_) {}
    if (response.statusCode < 200 || response.statusCode >= 300 || payload['error'] != null) {
      final message = payload['error']?.toString() ?? 'Backend request failed (${response.statusCode}). Please retry.';
      if (response.statusCode == 401) throw Exception('Your session has expired. Please sign out and sign in again.');
      if (response.statusCode == 403) throw Exception(message);
      throw Exception(message);
    }
    return payload;
  }
  Future<void> recordInstallAttribution({required String installId, required String referralCode, required String source, required int installBeginTimestampSeconds}) async {
    final response = await http.post(Uri.parse('$_workerBaseUrl/v1/recordInstallAttribution'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'installId': installId, 'referralCode': referralCode, 'source': source, 'installBeginTimestampSeconds': installBeginTimestampSeconds}),
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) throw Exception('Attribution request failed (' + response.statusCode.toString() + ').');
  }

  Future<void> ensureProfile({required String name, required String phone, String referralCode = '', String installId = ''}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again and retry registration.');
    final idToken = await user.getIdToken(true);
    final prefs = await SharedPreferences.getInstance();
    final resolvedInstallId = installId.isNotEmpty ? installId : (prefs.getString('ba_installation_id') ?? '');
    final resolvedReferralCode = referralCode.isNotEmpty ? referralCode : (prefs.getString('ba_install_referral_code') ?? '');
    final response = await http.post(
      Uri.parse('$_workerBaseUrl/v1/ensureProfile'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $idToken',
      },
      body: jsonEncode({'name': name, 'phone': phone, 'referralCode': resolvedReferralCode, 'installId': resolvedInstallId}),
    ).timeout(const Duration(seconds: 25));
    Map<String, dynamic> payload = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) payload = decoded;
    } catch (_) {}
    if (response.statusCode < 200 || response.statusCode >= 300 || payload['ok'] != true) {
      throw Exception(payload['error']?.toString() ?? 'Registration backend failed (${response.statusCode}). Please retry.');
    }
  }

  Future<void> joinMatch({required String matchId, required String ign, required String gameUid, required int slot, required String position}) async {
    await _call('joinMatch', {
      'matchId': matchId, 'ign': ign, 'gameUid': gameUid, 'slot': slot,
      'position': position, 'operationId': newOperationId('JOIN'),
    });
  }

  Future<void> submitDeposit({required int amount, required String utr, required String screenshotBase64, required String screenshotName, String paymentMethodId = 'legacy_default'}) async {
    await _call('submitDeposit', {
      'amount': amount, 'utr': utr, 'screenshotBase64': screenshotBase64,
      'screenshotName': screenshotName, 'paymentMethodId': paymentMethodId, 'operationId': newOperationId('DEP'),
    });
  }

  Future<Map<String, dynamic>> adminSavePaymentMethod({required String id, required String name, required String upiId, bool active = true, bool isPrimary = false, String bankName = '', String accountName = '', String accountNumber = '', String ifsc = ''}) =>
      _call('adminSavePaymentMethod', {'id': id, 'name': name, 'upiId': upiId, 'active': active, 'isPrimary': isPrimary, 'bankName': bankName, 'accountName': accountName, 'accountNumber': accountNumber, 'ifsc': ifsc});

  Future<void> adminDeactivatePaymentMethod(String id) async {
    await _call('adminDeactivatePaymentMethod', {'id': id});
  }

  Future<void> submitWithdrawal({required int amount, required String upiId}) async {
    await _call('submitWithdrawal', {'amount': amount, 'upiId': upiId, 'operationId': newOperationId('WDR')});
  }

  Future<void> adminReviewDeposit({required String requestId, required bool approve, String reason = ''}) async {
    await _call('adminReviewDeposit', {'requestId': requestId, 'decision': approve ? 'APPROVE' : 'REJECT', 'reason': reason});
  }

  Future<void> adminReviewWithdrawal({required String requestId, required bool approve, String reason = ''}) async {
    await _call('adminReviewWithdrawal', {'requestId': requestId, 'decision': approve ? 'APPROVE' : 'REJECT', 'reason': reason});
  }

  Future<void> adminSetUserBlocked({required String userId, required bool blocked, String reason = ''}) async {
    await _call('adminSetUserBlocked', {'userId': userId, 'blocked': blocked, 'reason': reason});
  }

  Future<void> adminAdjustWallet({required String userId, required String bucket, required double delta, required String reason}) async {
    await _call('adminAdjustWallet', {
      'userId': userId, 'bucket': bucket, 'delta': delta, 'reason': reason,
      'operationId': newOperationId('ADJ'),
    });
  }

  Future<Map<String, dynamic>> getMatchSecret(String matchId) => _call('getMatchSecret', {'matchId': matchId});

  Future<Map<String, dynamic>> adminGetMatchSecret(String matchId) =>
      _call('adminGetMatchSecret', {'matchId': matchId});

  Future<void> adminSaveMatchSecrets({required String matchId, required String roomId, required String roomPassword}) async {
    await _call('adminSaveMatchSecrets', {'matchId': matchId, 'roomId': roomId, 'roomPassword': roomPassword});
  }

  Future<void> adminCancelMatch({required String matchId, required String reason}) async {
    await _call('adminCancelMatch', {'matchId': matchId, 'reason': reason});
  }

  Future<void> adminSettleMatch({required String matchId, required String resultNote, required List<Map<String, dynamic>> results}) async {
    await _call('adminSettleMatch', {'matchId': matchId, 'resultNote': resultNote, 'results': results});
  }
}
