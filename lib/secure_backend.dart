import 'dart:math' as math;
import 'package:cloud_functions/cloud_functions.dart';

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
    await _call('ensureProfile', {'name': name, 'phone': phone, 'referralCode': referralCode});
  }

  Future<void> joinMatch({required String matchId, required String ign, required String gameUid, required int slot, required String position}) async {
    await _call('joinMatch', {
      'matchId': matchId, 'ign': ign, 'gameUid': gameUid, 'slot': slot,
      'position': position, 'operationId': newOperationId('JOIN'),
    });
  }

  Future<void> submitDeposit({
    required int amount,
    required String utr,
    required String screenshotBase64,
    required String screenshotName,
    String paymentMethodId = 'legacy_default',
  }) async {
    await _call('submitDeposit', {
      'amount': amount, 'utr': utr, 'screenshotBase64': screenshotBase64,
      'screenshotName': screenshotName, 'paymentMethodId': paymentMethodId,
      'operationId': newOperationId('DEP'),
    });
  }

  Future<Map<String, dynamic>> adminSavePaymentMethod({
    required String id,
    required String name,
    required String upiId,
    bool active = true,
    bool isPrimary = false,
    String bankName = '',
    String accountName = '',
    String accountNumber = '',
    String ifsc = '',
  }) => _call('adminSavePaymentMethod', {
    'id': id, 'name': name, 'upiId': upiId, 'active': active,
    'isPrimary': isPrimary, 'bankName': bankName, 'accountName': accountName,
    'accountNumber': accountNumber, 'ifsc': ifsc,
  });

  Future<void> adminDeactivatePaymentMethod(String id) async {
    await _call('adminDeactivatePaymentMethod', {'id': id});
  }

  Future<void> submitWithdrawal({required int amount, required String upiId}) async {
    await _call('submitWithdrawal', {'amount': amount, 'upiId': upiId, 'operationId': newOperationId('WDR')});
  }

  Future<void> adminPublishAnnouncement({required String title, required String body}) async {
    await _call('adminPublishAnnouncement', {
      'title': title,
      'body': body,
      'operationId': newOperationId('ANN'),
    });
  }

  Future<Map<String, dynamic>> adminNotifyMatchPlayers({
    required String matchId,
    required String title,
    required String body,
  }) => _call('adminNotifyMatchPlayers', {
    'matchId': matchId,
    'title': title,
    'body': body,
    'operationId': newOperationId('MATCH_NOTICE'),
  });

  Future<void> adminReviewDeposit({required String requestId, required bool approve, String reason = ''}) async {
    await _call('adminReviewDeposit', {'requestId': requestId, 'decision': approve ? 'APPROVE' : 'REJECT', 'reason': reason});
  }

  Future<void> adminReviewWithdrawal({
    required String requestId,
    required bool approve,
    String reason = '',
    String transactionReference = '',
  }) async {
    await _call('adminReviewWithdrawal', {
      'requestId': requestId,
      'decision': approve ? 'APPROVE' : 'REJECT',
      'reason': reason,
      'transactionReference': transactionReference,
    });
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

  Future<Map<String, dynamic>> adminBackfillLeaderboard() =>
      _call('adminBackfillLeaderboard', {});

  Future<void> adminBackfillPrizeAnalytics() async {
    await _call('adminBackfillPrizeAnalytics', {});
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _call('markNotificationRead', {'notificationId': notificationId});
  }

  Future<void> adminBackfillMatchSchedules() async {
    await _call('adminBackfillMatchSchedules', {});
  }

  Future<void> adminSettleMatch({required String matchId, required String resultNote, required List<Map<String, dynamic>> results}) async {
    await _call('adminSettleMatch', {'matchId': matchId, 'resultNote': resultNote, 'results': results});
  }
}
