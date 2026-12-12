import 'dart:convert';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_functions/cloud_functions.dart';

/// Security-sensitive writes are executed by authenticated callable functions.
/// This client deliberately contains no direct Firestore wallet mutation logic.
class SecureBackend {
  SecureBackend._();
  static final SecureBackend instance = SecureBackend._();

  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  static const String _workerBaseUrl = 'https://battle-arena-backend.moeenpinjari668.workers.dev';

  String newOperationId(String prefix) {
    final random = math.Random.secure();
    final suffix = List<int>.generate(18, (_) => random.nextInt(256))
        .map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_$suffix';
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final result = await _functions.httpsCallable(name).call<Map<String, dynamic>>(data);
      return Map<String, dynamic>.from(result.data);
    } on FirebaseFunctionsException catch (error) {
      final code = error.code.toLowerCase();
      if (code == 'not-found') {
        throw Exception('Backend function "$name" is not deployed in asia-south1. Ask the administrator to deploy the Firebase Functions from this project.');
      }
      if (code == 'unauthenticated') {
        throw Exception('Your session has expired. Please sign out and sign in again.');
      }
      if (code == 'permission-denied') {
        throw Exception(error.message ?? 'You are not authorized to perform this action.');
      }
      throw Exception('Backend request failed ($code): ${error.message ?? 'Please try again.'}');
    }
  }

  Future<void> ensureProfile({required String name, required String phone, String referralCode = ''}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again and retry registration.');
    final idToken = await user.getIdToken(true);
    final response = await http.post(
      Uri.parse('$_workerBaseUrl/v1/ensureProfile'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $idToken',
      },
      body: jsonEncode({'name': name, 'phone': phone, 'referralCode': referralCode}),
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

  Future<void> submitDeposit({required int amount, required String utr, required String screenshotBase64, required String screenshotName}) async {
    await _call('submitDeposit', {
      'amount': amount, 'utr': utr, 'screenshotBase64': screenshotBase64,
      'screenshotName': screenshotName, 'operationId': newOperationId('DEP'),
    });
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
