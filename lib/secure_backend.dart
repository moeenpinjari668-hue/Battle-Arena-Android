import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';

/// Security-sensitive writes are executed by authenticated callable functions.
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
    if (user == null) {
      throw Exception('Your session has expired. Please sign in again.');
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Could not verify your Firebase session. Please sign in again.');
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client
          .postUrl(Uri.parse('${_workerBaseUrl}/v1/${name}'))
          .timeout(const Duration(seconds: 20));
      request.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${token}')
        ..contentType = ContentType.json
        ..set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode(data));

      final response = await request.close().timeout(const Duration(seconds: 30));
      final responseBody = await response.transform(utf8.decoder).join();
      Map<String, dynamic> payload = {};
      if (responseBody.isNotEmpty) {
        try {
          final decoded = jsonDecode(responseBody);
          if (decoded is Map<String, dynamic>) payload = decoded;
        } on FormatException {
          throw Exception('Backend returned an invalid response. Please try again.');
        }
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = payload['error']?.toString();
        if (response.statusCode == 401) {
          throw Exception('Your session has expired. Please sign out and sign in again.');
        }
        if (response.statusCode == 403) {
          throw Exception(message ?? 'You are not authorized to perform this action.');
        }
        throw Exception(message ?? 'Backend request failed (${response.statusCode}). Please try again.');
      }
      return payload;
    } on SocketException {
      throw Exception('Network connection failed. Check your internet and try again.');
    } on HttpException {
      throw Exception('Could not reach the Battle Arena backend. Please try again.');
    } on FormatException {
      throw Exception('Backend returned an invalid response. Please try again.');
    } finally {
      client.close(force: true);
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

  Future<Map<String, dynamic>> adminNotifyUsers({required List<String> userIds, required String title, required String body}) => _call('adminNotifyUsers', {
    'userIds': userIds, 'title': title, 'body': body, 'operationId': newOperationId('USER_NOTICE'),
  });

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

  Future<void> adminCreateMatch({
    required String matchId, required String title, required String mode,
    required String map, required String matchTime, required DateTime scheduledAt,
    required int entryFee, required int prizePool, required int perKill,
    required int totalSlots, required String banner,
  }) async {
    await _call('adminCreateMatch', {
      'matchId': matchId, 'title': title, 'mode': mode, 'map': map,
      'matchTime': matchTime, 'scheduledAt': scheduledAt.toIso8601String(),
      'entryFee': entryFee, 'prizePool': prizePool, 'perKill': perKill,
      'totalSlots': totalSlots, 'banner': banner, 'version': 'FF MAX',
    });
  }

  Future<void> adminUpdateMatch({
    required String matchId, required String title, required String map,
    required String matchTime, required DateTime scheduledAt,
    required int entryFee, required int prizePool, required int perKill,
    required int totalSlots, bool clearRoomSecrets = false,
  }) async {
    await _call('adminUpdateMatch', {
      'matchId': matchId, 'title': title, 'map': map, 'matchTime': matchTime,
      'scheduledAt': scheduledAt.toIso8601String(), 'entryFee': entryFee,
      'prizePool': prizePool, 'perKill': perKill, 'totalSlots': totalSlots,
      'clearRoomSecrets': clearRoomSecrets,
    });
  }

  Future<void> adminCloneMatch({required String sourceMatchId, required String newMatchId}) async {
    await _call('adminCloneMatch', {'sourceMatchId': sourceMatchId, 'newMatchId': newMatchId});
  }
  Future<void> adminSoftDeleteMatch(String matchId) async {
    await _call('adminSoftDeleteMatch', {'matchId': matchId});
  }
  Future<void> adminSetMatchLive(String matchId) async {
    await _call('adminSetMatchLive', {'matchId': matchId});
  }

  Future<Map<String, dynamic>> getReferralStats() => _call('getReferralStats', {});
}
