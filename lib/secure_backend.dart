import 'dart:math' as math;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Security-sensitive writes are executed by authenticated callable functions.
/// This client deliberately contains no direct Firestore wallet mutation logic.
class SecureBackend {
  SecureBackend._();
  static final SecureBackend instance = SecureBackend._();

  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');

  String newOperationId(String prefix) {
    final random = math.Random.secure();
    final suffix = List<int>.generate(18, (_) => random.nextInt(256))
        .map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_$suffix';
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    final result = await _functions.httpsCallable(name).call<Map<String, dynamic>>(data);
    return Map<String, dynamic>.from(result.data);
  }

  Future<void> ensureProfile({required String name, required String phone, String referralCode = ''}) async {
    await _call('ensureProfile', {'name': name, 'phone': phone, 'referralCode': referralCode});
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

  Future<Map<String, dynamic>> adminGetMatchSecret(String matchId) async {
    final match = await FirebaseFirestore.instance.collection('matches').doc(matchId).get();
    if (!match.exists) throw Exception('Match not found.');
    final secret = await FirebaseFirestore.instance.collection('match_secrets').doc(matchId).get();
    if (!secret.exists) return {'roomId': '', 'roomPassword': '', 'configured': false};
    final data = secret.data() ?? <String, dynamic>{};
    return {
      'roomId': (data['roomId'] ?? '').toString(),
      'roomPassword': (data['roomPassword'] ?? '').toString(),
      'configured': true,
    };
  }

  Future<void> adminSaveMatchSecrets({required String matchId, required String roomId, required String roomPassword}) async {
    final matchRef = FirebaseFirestore.instance.collection('matches').doc(matchId);
    final secretRef = FirebaseFirestore.instance.collection('match_secrets').doc(matchId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final match = await transaction.get(matchRef);
      if (!match.exists) throw Exception('Match not found.');
      transaction.set(secretRef, {
        'matchId': matchId,
        'roomId': roomId.trim(),
        'roomPassword': roomPassword.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': FirebaseAuth.instance.currentUser!.uid,
      }, SetOptions(merge: true));
    });
  }

  Future<void> adminCancelMatch({required String matchId, required String reason}) async {
    await _call('adminCancelMatch', {'matchId': matchId, 'reason': reason});
  }

  Future<void> adminSettleMatch({required String matchId, required String resultNote, required List<Map<String, dynamic>> results}) async {
    await _call('adminSettleMatch', {'matchId': matchId, 'resultNote': resultNote, 'results': results});
  }
}
