// ============================================================================
// BATTLE ARENA - ULTRA PREMIUM ESPORTS PLATFORM (FINAL PART 1)
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'secure_backend.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

const FirebaseOptions kFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyAx-SBwbOQR8NPnnC2cbc38gMeiTIIhvc4',
  authDomain: 'moeen-3fe9f.firebaseapp.com',
  projectId: 'moeen-3fe9f',
  storageBucket: 'moeen-3fe9f.firebasestorage.app',
  messagingSenderId: '198243494689',
  appId: '1:198243494689:android:eb8e989255c573e76cec60',
);

class AppConfig {
  static const String appName = 'Battle Arena';
  static const String downloadUrl = 'https://www.mediafire.com/file/3oyhq26hm20kpy0/Battel_Arena.apk/file';
  static const String referralShareUrl = 'https://battle-arena-site2.vercel.app/';
  static const String upiNumber = '218853273';
  static const String upiId = '9763151620@ybl';
  static const String supportEmail = 'herebattlearenasupport@gmail.com';
  static const String adminEmail = 'adminpanel95841620@gmail.com';
  
  static const int minDeposit = 11;
  static const int maxDeposit = 1000;
  static const int minWithdraw = 11;
  static const int maxWithdraw = 1000;


  static const String youtubeUrl = 'https://youtube.com/@battle_arena_0?feature=shared';
  static const String telegramUrl = 'https://t.me/the_battlearena_official';
  static const String instagramUrl = 'https://www.instagram.com/official_battlearena/';
  static const String discordUrl = 'https://discord.gg/yBaY6ktH';
  static const String whatsappChannelUrl = 'https://whatsapp.com/channel/0029Vb9knPRKmCPU8qw6Av1S';
}

class AppColors {
  static const Color background = Color(0xFF0B0E17);
  static const Color surface = Color(0xFF131B2E);
  static const Color surfaceLight = Color(0xFF1E293B);
  static const Color cardBorder = Color(0xFF2E3D5C);
  static const Color cyan = Color(0xFF00F0FF);
  static const Color green = Color(0xFF10B981);
  static const Color gold = Color(0xFFFACC15);
  static const Color orange = Color(0xFFF59E0B);
  static const Color red = Color(0xFFEF4444);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);
}

Future<void> openExternalUrl(BuildContext context, String urlString) async {
  final trimmed = urlString.trim();
  if (trimmed.isEmpty) return;
  final Uri? uri = Uri.tryParse(trimmed);
  if (uri == null) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    await Clipboard.setData(ClipboardData(text: trimmed));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Link copied: $trimmed')));
    }
  }
}

/// Premium Battle Arena shimmer used while local banners and screens are preparing.
class PremiumShimmer extends StatefulWidget {
  final BorderRadius borderRadius;
  const PremiumShimmer({super.key, this.borderRadius = BorderRadius.zero});

  @override
  State<PremiumShimmer> createState() => _PremiumShimmerState();
}

class _PremiumShimmerState extends State<PremiumShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0B1020),
                  Color(0xFF151F35),
                  Color(0xFF10182B),
                ],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final shift = -1.5 + (_controller.value * 3.0);
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(shift, -0.15),
                    end: Alignment(shift + 1.0, 0.15),
                    colors: const [
                      Colors.transparent,
                      Color(0x0837E8F5),
                      Color(0x5578F7FF),
                      Color(0x22FFFFFF),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.34, 0.50, 0.62, 1.0],
                  ),
                ),
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.cyan.withOpacity(0.0),
                    AppColors.cyan.withOpacity(0.75),
                    const Color(0xFF8B5CF6).withOpacity(0.55),
                    AppColors.cyan.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PremiumLoadingView extends StatelessWidget {
  final bool compact;
  final String message;
  const PremiumLoadingView({
    super.key,
    this.compact = false,
    this.message = 'PREPARING YOUR ARENA',
  });

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return const SizedBox(
        width: 132,
        height: 5,
        child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8))),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.cyan.withOpacity(0.75)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cyan.withOpacity(0.18),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(21),
                  child: buildAppLogo(size: 88, radius: 21, showGlow: false),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'BATTLE ARENA',
                style: GoogleFonts.orbitron(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.rajdhani(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.cyan,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 26),
              const SizedBox(
                width: 190,
                height: 6,
                child: PremiumShimmer(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget buildAppLogo({double size = 64, double radius = 16, bool showGlow = true}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.cyan.withOpacity(0.75), width: 1.5),
      boxShadow: showGlow ? [BoxShadow(color: AppColors.cyan.withOpacity(0.35), blurRadius: 16, spreadRadius: 2)] : null,
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius - 1.5),
      child: Image.asset(
        'assets/app_logo.png',
        fit: BoxFit.cover,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.cyan, Color(0xFF6366F1)])),
          child: Center(child: Icon(Icons.sports_esports, size: size * 0.55, color: Colors.black)),
        ),
      ),
    ),
  );
}

void showCustomDialog({required BuildContext context, required String title, required String message, required IconData icon, required Color color, String btnText = 'CONFIRM', VoidCallback? onBtnPressed}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.8), width: 1.5),
          boxShadow: [BoxShadow(color: color.withOpacity(0.25), blurRadius: 25, spreadRadius: 2)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: color)), child: Icon(icon, color: color, size: 36)),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.w900, color: color, letterSpacing: 1)),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4)),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: onBtnPressed ?? () => Navigator.pop(ctx), child: Text(btnText, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1)))),
          ],
        ),
      ),
    ),
  );
}

Future<bool> _showExactAmountConfirmation(
  BuildContext context, {
  required String title,
  required String amount,
  required String description,
}) async {
  final amountController = TextEditingController();
  bool isWrongAmount = false;
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          title,
          style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(description, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            Text(
              amount,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.cyan,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Type the exact amount',
                errorText: isWrongAmount ? 'Amount does not match. Try again.' : null,
                filled: true,
                fillColor: AppColors.surfaceLight,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.cyan,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              if (amountController.text.trim() != amount) {
                setDialogState(() => isWrongAmount = true);
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: const Text('CONFIRM AMOUNT', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    ),
  );
  amountController.dispose();
  return confirmed == true;
}

bool _isVersionBelow(String currentVersion, String minimumVersion) {
  List<int> parseVersion(String value) {
    final core = value.trim().split('+').first.split('-').first;
    return core.split('.').map((part) => int.tryParse(part) ?? 0).toList();
  }

  final current = parseVersion(currentVersion);
  final minimum = parseVersion(minimumVersion);
  final length = current.length > minimum.length ? current.length : minimum.length;
  for (var i = 0; i < length; i++) {
    final currentPart = i < current.length ? current[i] : 0;
    final minimumPart = i < minimum.length ? minimum[i] : 0;
    if (currentPart < minimumPart) return true;
    if (currentPart > minimumPart) return false;
  }
  return false;
}

class GameModeItem {
  final String title, banner, coverBanner, subtitle;
  const GameModeItem({required this.title, required this.banner, required this.coverBanner, required this.subtitle});
}

// Firestore may still contain legacy PNG banner paths. The Android build
// packages the converted WebP assets, so normalize local PNG paths at the
// model boundary. Remote image URLs and other paths remain unchanged.
String normalizeTournamentBannerPath(String banner) {
  final path = banner.trim();
  if (path.isEmpty || path.startsWith('http://') || path.startsWith('https://')) {
    return path;
  }
  if (path.toLowerCase().endsWith('.png')) {
    return '${path.substring(0, path.length - 4)}.webp';
  }
  return path;
}

class TournamentMatch {
  final String id, title, mode, map, version, banner;
  int prizePool, perKill, entryFee, totalSlots, filledSlots;
  String matchTime, status, roomId, roomPassword;
  String? winner;
  String? rejectReason;
  bool isRoomRevealed;
  String? resultTime;
  String? resultNote;
  DateTime? scheduledAt;

  TournamentMatch({
    required this.id,
    required this.title,
    required this.mode,
    required this.map,
    required this.version,
    required String banner,
    required this.prizePool,
    required this.perKill,
    required this.entryFee,
    required this.totalSlots,
    required this.filledSlots,
    required this.matchTime,
    required this.status,
    required this.roomId,
    required this.roomPassword,
    this.winner,
    this.rejectReason,
    this.isRoomRevealed = false,
    this.resultTime,
    this.resultNote,
    this.scheduledAt,
  }) : banner = normalizeTournamentBannerPath(banner);

  TournamentMatch copyWith({
    String? title,
    String? mode,
    String? map,
    String? version,
    String? banner,
    int? prizePool,
    int? perKill,
    int? entryFee,
    int? totalSlots,
    int? filledSlots,
    String? matchTime,
    String? status,
    String? winner,
    String? roomId,
    String? roomPassword,
    String? rejectReason,
    bool? isRoomRevealed,
    String? resultTime,
    String? resultNote,
    DateTime? scheduledAt,
  }) {
    return TournamentMatch(
      id: id,
      title: title ?? this.title,
      mode: mode ?? this.mode,
      map: map ?? this.map,
      version: version ?? this.version,
      banner: banner ?? this.banner,
      prizePool: prizePool ?? this.prizePool,
      perKill: perKill ?? this.perKill,
      entryFee: entryFee ?? this.entryFee,
      totalSlots: totalSlots ?? this.totalSlots,
      filledSlots: filledSlots ?? this.filledSlots,
      matchTime: matchTime ?? this.matchTime,
      status: status ?? this.status,
      winner: winner ?? this.winner,
      roomId: roomId ?? this.roomId,
      roomPassword: roomPassword ?? this.roomPassword,
      rejectReason: rejectReason ?? this.rejectReason,
      isRoomRevealed: isRoomRevealed ?? this.isRoomRevealed,
      resultTime: resultTime ?? this.resultTime,
      resultNote: resultNote ?? this.resultNote,
      scheduledAt: scheduledAt ?? this.scheduledAt,
    );
  }
}

TournamentMatch applyMatchOverrides(TournamentMatch base, Map<String, dynamic>? data) {
  if (data == null) return base;
  return base.copyWith(
    title: (data['title'] as String?) ?? base.title,
    mode: (data['mode'] as String?) ?? base.mode,
    map: (data['map'] as String?) ?? base.map,
    version: (data['version'] as String?) ?? base.version,
    banner: (data['banner'] as String?) ?? base.banner,
    prizePool: (data['prizePool'] as num?)?.toInt() ?? base.prizePool,
    perKill: (data['perKill'] as num?)?.toInt() ?? base.perKill,
    entryFee: (data['entryFee'] as num?)?.toInt() ?? base.entryFee,
    totalSlots: (data['totalSlots'] as num?)?.toInt() ?? base.totalSlots,
    filledSlots: (data['filledSlots'] as num?)?.toInt() ?? base.filledSlots,
    matchTime: (data['matchTime'] as String?) ?? base.matchTime,
    scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : base.scheduledAt,
    status: (data['status'] as String?) ?? base.status,
    winner: (data['winner'] as String?) ?? base.winner,
    roomId: (data['roomId'] as String?) ?? base.roomId,
    roomPassword: (data['roomPassword'] as String?) ?? base.roomPassword,
    rejectReason: (data['rejectReason'] as String?) ?? base.rejectReason,
    isRoomRevealed: (data['isRoomRevealed'] as bool?) ?? base.isRoomRevealed,
    resultTime: (data['resultTime'] as String?) ?? base.resultTime,
    resultNote: (data['resultNote'] as String?) ?? base.resultNote,
  );
}

class LeaderboardEntry {
  final int rank, kills, won;
  final String name, avatar;
  const LeaderboardEntry({required this.rank, required this.name, required this.kills, required this.won, required this.avatar});
}

final List<GameModeItem> kGameModes = [
  const GameModeItem(title: 'Solo Survival Bermuda', banner: 'assets/banner_01.png', coverBanner: 'assets/cover_banner_01.png', subtitle: '48 Players • Bermuda Full Map'),
  const GameModeItem(title: 'Duo BR Full Map Tournament', banner: 'assets/banmer_02.png', coverBanner: 'assets/cover_banner_02.png', subtitle: '4 Players • 2 Groups • 2 Slots Each'),
  const GameModeItem(title: 'Lone Wolf 10₹ Tournament', banner: 'assets/banner_03.png', coverBanner: 'assets/cover_banner_03.png', subtitle: '2 Players • Lone Wolf'),
  const GameModeItem(title: 'CS 1v1 OneTap Tournament', banner: 'assets/banner_04.png', coverBanner: 'assets/cover_banner_04.png', subtitle: '2 Players • One Tap'),
  const GameModeItem(title: 'Clash Squad 1v1 Tournament', banner: 'assets/banner_05.png', coverBanner: 'assets/cover_banner_05.png', subtitle: '2 Players • Clash Squad'),
  const GameModeItem(title: 'LW Headshot Tournament', banner: 'assets/banner_06.png', coverBanner: 'assets/cover_banner_06.png', subtitle: '2 Players • Headshot Only'),
  const GameModeItem(title: 'Clash Squad 2v2 Tournament', banner: 'assets/banner_07.png', coverBanner: 'assets/cover_banner_07.png', subtitle: '4 Players • 2 Groups • 2 Slots Each'),
  const GameModeItem(title: 'Free Match', banner: 'assets/banner_08.png', coverBanner: 'assets/cover_banner_08.png', subtitle: '48 Players • Free Entry'),
];

final List<TournamentMatch> kMatches = [
  TournamentMatch(id: 'BA-101', title: 'Solo Survival Bermuda', mode: 'Solo Survival Bermuda', map: 'Bermuda Full Map', version: 'FF MAX', banner: 'assets/banner_01.png', prizePool: 800, perKill: 20, entryFee: 20, totalSlots: 48, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-102', title: 'Duo BR Full Map Tournament', mode: 'Duo BR Full Map Tournament', map: 'Bermuda Full Map', version: 'FF MAX', banner: 'assets/banmer_02.png', prizePool: 1000, perKill: 25, entryFee: 30, totalSlots: 4, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-103', title: 'Lone Wolf 10₹ Tournament', mode: 'Lone Wolf 10₹ Tournament', map: 'Iron Cage', version: 'FF MAX', banner: 'assets/banner_03.png', prizePool: 20, perKill: 0, entryFee: 10, totalSlots: 2, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-104', title: 'CS 1v1 OneTap Tournament', mode: 'CS 1v1 OneTap Tournament', map: 'CS Bermuda', version: 'FF MAX', banner: 'assets/banner_04.png', prizePool: 120, perKill: 30, entryFee: 40, totalSlots: 2, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-105', title: 'Clash Squad 1v1 Tournament', mode: 'Clash Squad 1v1 Tournament', map: 'CS Iron Cage', version: 'FF MAX', banner: 'assets/banner_05.png', prizePool: 100, perKill: 25, entryFee: 40, totalSlots: 2, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-106', title: 'LW Headshot Tournament', mode: 'LW Headshot Tournament', map: 'Iron Cage', version: 'FF MAX', banner: 'assets/banner_06.png', prizePool: 150, perKill: 30, entryFee: 50, totalSlots: 2, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-107', title: 'Clash Squad 2v2 Tournament', mode: 'Clash Squad 2v2 Tournament', map: 'CS Bermuda', version: 'FF MAX', banner: 'assets/banner_07.png', prizePool: 300, perKill: 25, entryFee: 40, totalSlots: 4, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
  TournamentMatch(id: 'BA-108', title: 'Free Match', mode: 'Free Match', map: 'Bermuda Full Map', version: 'FF MAX', banner: 'assets/banner_08.png', prizePool: 200, perKill: 5, entryFee: 0, totalSlots: 48, filledSlots: 0, matchTime: 'TBD', status: 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD'),
];

String _normalizeModeKey(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

int _defaultSlotsForMode(String mode) {
  final key = _normalizeModeKey(mode);
  if (key == 'duobrfullmaptournament' || key == 'clashsquad2v2tournament') return 4;
  if (key.contains('lonewolf') || key.contains('cs1v1') || key.contains('clashsquad1v1') || key.contains('onetap') || key.contains('lwheadshot')) return 2;
  return 48;
}

String _defaultMapForMode(String mode) {
  final key = _normalizeModeKey(mode);
  if (key == 'lonewolf10tournament' || key == 'lwheadshottournament') return 'Iron Cage';
  if (key == 'cs1v1onetaptournament' || key == 'clashsquad2v2tournament') return 'CS Bermuda';
  if (key == 'clashsquad1v1tournament') return 'CS Iron Cage';
  return 'Bermuda Full Map';
}

bool _usesTwoGroupSlotLayout(TournamentMatch match) {
  final mode = _normalizeModeKey(match.mode);
  final title = _normalizeModeKey(match.title);
  return [mode, title].any((key) =>
      (key.contains('duobr') && key.contains('fullmap')) ||
      (key.contains('clashsquad') && key.contains('2v2')));
}

bool _matchBelongsToGameMode(TournamentMatch match, GameModeItem mode) {
  final selected = _normalizeModeKey(mode.title);
  final matchMode = _normalizeModeKey(match.mode);
  final matchTitle = _normalizeModeKey(match.title);

  // Classify by the match's explicit mode/title fields only. A banner is a
  // presentation asset and must never determine tournament identity.
  final isCsOneTap = matchMode.contains('cs1v1') ||
      matchMode.contains('clashsquad1v1') ||
      matchMode.contains('onetap') ||
      matchTitle.contains('cs1v1') ||
      matchTitle.contains('clashsquad1v1') ||
      matchTitle.contains('onetap');

  // LW Headshot is a separate tournament from CS 1v1 OneTap. Reject CS
  // identifiers first so legacy titles or shared banners cannot leak in.
  if (selected == _normalizeModeKey('LW Headshot Tournament')) {
    if (isCsOneTap) return false;
    return matchMode == 'lwheadshot' ||
        matchMode == 'lwheadshottournament' ||
        matchTitle.contains('lwheadshot') ||
        matchTitle.contains('lonewolfheadshot') ||
        (matchMode == 'lw' && (matchTitle.startsWith('lw') || matchTitle.contains('headshot')));
  }

  // Keep the legacy Lone Wolf category isolated from all CS 1v1 records.
  if (selected == _normalizeModeKey('Lone Wolf 10₹ Tournament')) {
    if (isCsOneTap) return false;
    return matchMode == 'lw' ||
        matchMode.contains('lonewolf') ||
        matchTitle.contains('lonewolf');
  }

  if (matchMode == selected || matchTitle == selected) return true;
  if (matchTitle.contains(selected)) return true;

  final aliases = <String, List<String>>{
    'Solo Survival Bermuda': ['solo', 'survival', 'solosurvival', 'bermuda'],
    'Duo BR Full Map Tournament': ['duo', 'duobr', 'brfullmap'],
    'CS 1v1 OneTap Tournament': ['cs1v1onetap', 'onetap', 'onetap1v1'],
    'Clash Squad 1v1 Tournament': ['clashsquad1v1'],
    'LW Headshot Tournament': ['lwheadshot', 'lonewolfheadshot'],
    'Clash Squad 2v2 Tournament': ['clashsquad2v2', 'cs2v2'],
    'Free Match': ['free', 'freematch'],
  };
  final keys = aliases[mode.title] ?? const <String>[];
  return keys.any((key) => matchMode.contains(key) || matchTitle.contains(key));
}

List<QueryDocumentSnapshot<Map<String, dynamic>>> _deduplicateMatchEntryDocs(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
) {
  final sorted = documents.toList();
  DateTime joinedAtOf(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final value = doc.data()['joinedAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  // Preserve the first reservation (oldest joinedAt) for each user and slot.
  sorted.sort((a, b) => joinedAtOf(a).compareTo(joinedAtOf(b)));
  final seenUsers = <String>{};
  final seenSlots = <int>{};
  final unique = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

  for (final doc in sorted) {
    final data = doc.data();
    final userId = (data['userId'] ?? '').toString().trim();
    final slot = (data['slot'] as num?)?.toInt();
    if (userId.isNotEmpty && seenUsers.contains(userId)) continue;
    if (slot != null && seenSlots.contains(slot)) continue;
    if (userId.isNotEmpty) seenUsers.add(userId);
    if (slot != null) seenSlots.add(slot);
    unique.add(doc);
  }
  return unique;
}

class MatchSlotManager {
  static final Map<String, Map<int, String>> _slotBookings = {};
  static Map<int, String> getSlotsForMatch(TournamentMatch match) {
    if (!_slotBookings.containsKey(match.id)) _slotBookings[match.id] = <int, String>{};
    return _slotBookings[match.id]!;
  }
  static void bookSlot(TournamentMatch match, int slotNumber, String ign) {
    final slots = getSlotsForMatch(match);
    slots[slotNumber] = ign;
    if (slots.length > match.filledSlots) match.filledSlots = slots.length;
  }
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              buildAppLogo(size: 90, radius: 22),
              const SizedBox(height: 24),
              const PremiumLoadingView(compact: true),
              const SizedBox(height: 14),
              const Text('BATTLE ARENA - LOADING...', style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  };

  try { SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light)); } catch (_) {}
  try { await Firebase.initializeApp(options: kFirebaseOptions); } catch (e) { debugPrint('Firebase init: $e'); }
  try { tz.initializeTimeZones(); } catch (e) { debugPrint('Timezone init: $e'); }

  try {
    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid);
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);
    const AndroidNotificationChannel highImportanceChannel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'Important Battle Arena match and account alerts.',
      importance: Importance.high,
      playSound: true,
    );
    final androidNotifications = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidNotifications?.createNotificationChannel(highImportanceChannel);
  } catch (e) { debugPrint('Local Notif init: $e'); }

  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        flutterLocalNotificationsPlugin.show(
          message.notification.hashCode, message.notification!.title, message.notification!.body,
          const NotificationDetails(android: AndroidNotificationDetails('high_importance_channel', 'High Importance Notifications', importance: Importance.high, priority: Priority.high, icon: '@mipmap/ic_launcher')),
        );
      }
    });
  } catch (e) { debugPrint('FCM init: $e'); }

  try { FlutterError.onError = (FlutterErrorDetails details) { FirebaseCrashlytics.instance.recordFlutterError(details); }; } catch (e) { debugPrint('Crashlytics init: $e'); }

  runApp(const BattleArenaApp());
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: kFirebaseOptions);
}

class BattleArenaApp extends StatelessWidget {
  const BattleArenaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.cyan,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.cyan,
          secondary: Color(0xFF8B7CFF),
          surface: AppColors.surface,
          error: AppColors.red,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
        cardTheme: CardThemeData(
          color: AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.cardBorder)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surfaceLight.withOpacity(0.72),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: AppColors.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: AppColors.cardBorder)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: AppColors.cyan, width: 1.5)),
          labelStyle: const TextStyle(color: AppColors.textSecondary),
          hintStyle: const TextStyle(color: AppColors.textMuted),
        ),
        textTheme: GoogleFonts.rajdhaniTextTheme(ThemeData.dark().textTheme).apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary),
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.94, end: 1.06).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut));
    Timer(const Duration(milliseconds: 2200), () {
      if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthGate()));
    });
  }

  @override
  void dispose() { _animCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaleTransition(scale: _pulseAnim, child: buildAppLogo(size: 110, radius: 26, showGlow: true)),
            const SizedBox(height: 26),
            Text('BATTLE ARENA', style: GoogleFonts.orbitron(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.textPrimary, letterSpacing: 4)),
            const SizedBox(height: 8),
            Text('ULTIMATE ESPORTS BATTLEGROUND', style: GoogleFonts.rajdhani(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.cyan, letterSpacing: 2)),
            const SizedBox(height: 36),
            const SizedBox(width: 190, height: 6, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8)))),
          ],
        ),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 4), () {
      if (!mounted || _navigated) return;
      _navigated = true;
      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) appNavigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (route) => false);
        else appNavigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
      } catch (_) {
        appNavigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    try {
      if (Firebase.apps.isEmpty) return const LoginScreen();
      return StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges().timeout(const Duration(seconds: 6), onTimeout: (sink) => sink.add(null)),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(
              backgroundColor: AppColors.background,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    buildAppLogo(size: 90, radius: 22),
                    const SizedBox(height: 24),
                    const PremiumLoadingView(compact: true),
                    const SizedBox(height: 14),
                    const Text('LOADING ARENA...', style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 12)),
                  ],
                ),
              ),
            );
          }
          if (snapshot.hasError) return const LoginScreen();
          if (snapshot.hasData && snapshot.data != null) {
            if (!_navigated) {
              _navigated = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) appNavigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (route) => false);
              });
            }
            return const Scaffold(backgroundColor: AppColors.background, body: Center(child: PremiumLoadingView(compact: true)));
          }
          return const LoginScreen();
        },
      );
    } catch (e) {
      return const LoginScreen();
    }
  }
}
// ============================================================================
// PART 2 of 4: AUTH SCREENS (LOGIN, FORGOT PASSWORD & CELEBRATION)
// ============================================================================

class CelebrationDialog extends StatefulWidget {
  final bool isSignUp;
  final String title;
  final String message;
  
  const CelebrationDialog({
    super.key,
    this.isSignUp = false,
    this.title = 'WELCOME TO BATTLE ARENA! 🎉',
    this.message = 'Login Successful! Prepare for Battle Glory!',
  });

  static Future<void> show(
    BuildContext context, {
    bool isSignUp = false,
    String? title,
    String? message,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CelebrationDialog(
        isSignUp: isSignUp,
        title: title ?? (isSignUp ? 'ACCOUNT CREATED! 🎉' : 'WELCOME BACK WARRIOR! 🎉'),
        message: message ??
            (isSignUp
                ? 'Your battle ID is active. Join contests & win cash prizes!'
                : 'Login Successful! The arena is primed for victory!'),
      ),
    );
  }

  @override
  State<CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<CelebrationDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  
  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..forward();
    
    Timer(const Duration(milliseconds: 3000), () {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF162036), Color(0xFF0C101B)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.cyan.withOpacity(0.8), width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.cyan.withOpacity(0.35),
              blurRadius: 30,
              spreadRadius: 4,
            )
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildAppLogo(size: 72, radius: 18),
            const SizedBox(height: 14),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.orbitron(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.cyan,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.cyan,
                  foregroundColor: Colors.black,
                ),
                onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
                child: const Text(
                  'ENTER ARENA ⚔️',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  bool _isLoading = false;

  Future<void> _sendRecovery() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      showCustomDialog(
        context: context,
        title: 'INVALID EMAIL',
        message: 'Please enter a valid registered email address.',
        icon: Icons.error_outline,
        color: AppColors.red,
      );
      return;
    }
    
    setState(() => _isLoading = true);
    
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'RESET LINK DISPATCHED',
          message: 'Password recovery email sent to $email.',
          icon: Icons.mark_email_read,
          color: AppColors.green,
          btnText: 'BACK TO LOGIN',
          onBtnPressed: () {
            Navigator.pop(context); // Closes dialog
            Navigator.pop(context); // Closes Forgot Password Screen
          },
        );
      }
    } catch (e) {
      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'ERROR',
          message: e.toString(),
          icon: Icons.warning,
          color: AppColors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cyan.withOpacity(0.1),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cyan.withOpacity(0.2),
                    blurRadius: 100,
                    spreadRadius: 50,
                  )
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cyan.withOpacity(0.3)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 20,
                      )
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: buildAppLogo(size: 80, radius: 20, showGlow: true)),
                      const SizedBox(height: 20),
                      Text(
                        'RECOVER ACCESS',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.orbitron(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.cyan,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter your registered email to receive a secure reset link.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 30),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: AppColors.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Registered Email',
                          prefixIcon: const Icon(Icons.email, color: AppColors.cyan),
                          filled: true,
                          fillColor: AppColors.surfaceLight.withOpacity(0.5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.cyan, width: 1.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Note: If you don\'t receive the email within 2 minutes, please check your Spam/Junk folder.',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.cyan,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _isLoading ? null : _sendRecovery,
                          child: _isLoading
                              ? const SizedBox(width: 92, height: 5, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8))))
                              : const Text(
                                  'SEND RESET LINK',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'BACK TO LOGIN',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isSignUp = false, _isLoading = false, _obscure = true, _acceptTerms = false;
  final _email = TextEditingController(),
      _pass = TextEditingController(),
      _name = TextEditingController(),
      _phone = TextEditingController(),
      _referral = TextEditingController();

  Future<void> _submit() async {
    if (_isSignUp && !_acceptTerms) {
      showCustomDialog(
        context: context,
        title: 'TERMS REQUIRED',
        message: 'Please agree to the Terms & Conditions.',
        icon: Icons.warning,
        color: AppColors.orange,
      );
      return;
    }
    
    final email = _email.text.trim(), password = _pass.text.trim();
    if (email.isEmpty || password.isEmpty) {
      showCustomDialog(
        context: context,
        title: 'FIELDS REQUIRED',
        message: 'Please fill email and password.',
        icon: Icons.warning,
        color: AppColors.orange,
      );
      return;
    }
    
    if (_isSignUp) {
      final passwordRegex = RegExp(r'^(?=.*[0-9]).{6,12}$');
      if (!passwordRegex.hasMatch(password)) {
        showCustomDialog(
          context: context,
          title: 'WEAK PASSWORD',
          message: 'Password must be 6-12 characters long and contain at least one number.',
          icon: Icons.security,
          color: AppColors.orange,
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    
    try {
      if (_isSignUp) {
        final phone = _phone.text.trim();
        if (phone.length < 10) {
          showCustomDialog(
            context: context,
            title: 'INVALID PHONE',
            message: 'Provide a valid 10-digit mobile number.',
            icon: Icons.phone_android,
            color: AppColors.orange,
          );
          setState(() => _isLoading = false);
          return;
        }

        try {
          final phoneQuery = await FirebaseFirestore.instance
              .collection('users')
              .where('phone', isEqualTo: phone)
              .get();
          if (phoneQuery.docs.isNotEmpty) {
            showCustomDialog(
              context: context,
              title: 'MOBILE IN USE',
              message: 'This mobile number is already registered.',
              icon: Icons.phone_android,
              color: AppColors.red,
            );
            setState(() => _isLoading = false);
            return;
          }
        } catch (e) {
          debugPrint('Phone check bypassed due to permission');
        }

        final cred = await FirebaseAuth.instance
                  .createUserWithEmailAndPassword(email: email, password: password);
          final user = cred.user;
          if (user != null) {
            final rawName = _name.text.trim().isEmpty ? 'WARRIOR' : _name.text.trim();
            await SecureBackend.instance.ensureProfile(
              name: rawName,
              phone: phone,
              referralCode: _referral.text.trim().toUpperCase(),
            );
          }
        } else {
        final credential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
        final signedInUser = credential.user;
        if (signedInUser != null) {
          // Idempotent: the callable creates a missing profile or repairs safe metadata.
          // This avoids sending users into the app with no player profile.
          await SecureBackend.instance.ensureProfile(
            name: signedInUser.displayName?.trim().isNotEmpty == true
                ? signedInUser.displayName!.trim()
                : (signedInUser.email?.split('@').first ?? 'WARRIOR'),
            phone: 'Not Provided',
          );
        }
      }
      
      if (mounted) {
        appNavigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainShell()),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        String msg = e.message ?? 'Auth Error';
        if (e.code == 'email-already-in-use') msg = 'This email is already registered.';
        if (e.code == 'wrong-password' || e.code == 'user-not-found') {
          msg = 'Invalid email or password.';
        }
        showCustomDialog(
          context: context,
          title: 'AUTH ERROR',
          message: msg,
          icon: Icons.security,
          color: AppColors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'SYSTEM ERROR',
          message: e.toString(),
          icon: Icons.error,
          color: AppColors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cyan.withOpacity(0.1),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cyan.withOpacity(0.2),
                    blurRadius: 100,
                    spreadRadius: 50,
                  )
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cyan.withOpacity(0.3)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 20,
                      )
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: buildAppLogo(size: 90, radius: 22, showGlow: true)),
                      const SizedBox(height: 16),
                      Text(
                        _isSignUp ? 'CREATE ACCOUNT' : 'WELCOME BACK',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.orbitron(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: _isSignUp ? AppColors.gold : AppColors.cyan,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_isSignUp) ...[
                        _buildPremiumField(_name, 'In-Game Name', Icons.person),
                        const SizedBox(height: 16),
                        _buildPremiumField(_phone, 'Mobile Number', Icons.phone, keyboardType: TextInputType.phone),
                        const SizedBox(height: 16),
                      ],
                      _buildPremiumField(_email, 'Email Address', Icons.email, keyboardType: TextInputType.emailAddress),
                      const SizedBox(height: 16),
                      _buildPremiumField(
                        _pass,
                        'Password',
                        Icons.lock,
                        obscure: _obscure,
                        suffix: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, color: AppColors.cyan),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      if (_isSignUp) ...[
                        const SizedBox(height: 16),
                        _buildPremiumField(_referral, 'Referral Code (Optional)', Icons.card_giftcard),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Checkbox(
                              value: _acceptTerms,
                              onChanged: (v) => setState(() => _acceptTerms = v!),
                              activeColor: AppColors.green,
                            ),
                            const Expanded(
                              child: Text(
                                'I agree to Terms & Conditions',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isSignUp ? AppColors.gold : AppColors.cyan,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _isLoading ? null : _submit,
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                  ),
                                )
                              : Text(
                                  _isSignUp ? 'REGISTER NOW' : 'ENTER ARENA',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    letterSpacing: 1,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () => setState(() => _isSignUp = !_isSignUp),
                        child: Text(
                          _isSignUp ? 'Already have an account? Login' : "Don't have an account? Register",
                          style: TextStyle(
                            color: _isSignUp ? AppColors.cyan : AppColors.gold,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      
                      // 🔥 FORGOT PASSWORD BUTTON - PROPERLY PLACED
                      if (!_isSignUp)
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ForgotPasswordScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(color: AppColors.cyan, fontSize: 13),
                          ),
                        ),
                      
                    ], // Closing Column children
                  ), // Closing Column
                ), // Closing Container
              ), // Closing SingleChildScrollView
            ), // Closing Center
          ), // Closing SafeArea
        ], // Closing Stack children
      ), // Closing Stack
    ); // Closing Scaffold
  }

  Widget _buildPremiumField(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    bool obscure = false,
    Widget? suffix,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textMuted),
        prefixIcon: Icon(icon, color: AppColors.cyan),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.surfaceLight.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cyan, width: 1.5),
        ),
      ),
    );
  }
}
// ============================================================================
// PART 3 of 4: MAIN SHELL, HOME SCREEN & MATCH CARDS
// ============================================================================

// ============================================================================
// MAIN SHELL (App Control Center)
// ============================================================================

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 2;
  final List<Widget> _pages = const [
    EarnScreen(),
    LeaderboardScreen(),
    HomeScreen(),
    MenuScreen()
  ];
  
  String _sessionId = DateTime.now().millisecondsSinceEpoch.toString();
  bool _alertShown = false;
  bool _welcomeShown = false;
  bool _updateShown = false;
  bool _tutorialShown = false;
  DateTime? _lastBackPress;
  StreamSubscription<String>? _fcmTokenRefreshSubscription;

  @override
  void dispose() {
    _fcmTokenRefreshSubscription?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initApp();
    _checkSingleDeviceLogin();
    _showWhatsAppPopup();
    // _checkDailyBonus(); //
  }

  void _showWhatsAppPopup() async {
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: true,
        barrierColor: Colors.black.withOpacity(0.72),
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF101827),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.cyan.withOpacity(0.55), width: 1.2),
              boxShadow: [
                BoxShadow(color: AppColors.cyan.withOpacity(0.12), blurRadius: 28, spreadRadius: 2),
                const BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 12)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.asset(
                          'assets/home_screen_banner_03.png',
                          width: double.infinity,
                          fit: BoxFit.cover,
                          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFF123B32),
                            child: const Center(child: Icon(Icons.forum_rounded, color: Color(0xFF25D366), size: 58)),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, const Color(0xFF101827).withOpacity(0.92)],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Material(
                          color: Colors.black.withOpacity(0.55),
                          shape: const CircleBorder(),
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 19),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        bottom: 12,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(color: Color(0xFF25D366), shape: BoxShape.circle),
                              child: const Icon(Icons.verified_rounded, color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 9),
                            const Text(
                              'OFFICIAL COMMUNITY',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      children: [
                        Text(
                          'STAY CONNECTED',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.cyan, letterSpacing: 0.8),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Join the Battle Arena WhatsApp Channel',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1.3),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Get official tournament announcements, match updates, room details and important community news — all in one place.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFFB7C3D3), fontSize: 12.5, height: 1.55),
                        ),
                        const SizedBox(height: 17),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              openExternalUrl(context, AppConfig.whatsappChannelUrl);
                            },
                            icon: const Icon(Icons.chat_rounded, size: 19),
                            label: const Text('JOIN OFFICIAL CHANNEL', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                          ),
                        ),
                        const SizedBox(height: 9),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('MAYBE LATER', style: TextStyle(color: Color(0xFF8795A8), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  void _initApp() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDocument = FirebaseFirestore.instance.collection('users').doc(user.uid);
    try {
      // Idempotent server-side profile bootstrap; never create wallet fields from client.
      await SecureBackend.instance.ensureProfile(
        name: user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? 'WARRIOR'),
        phone: 'Not Provided',
      );
    } catch (e) {
      debugPrint('Secure profile bootstrap failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.red,
          content: Text('Your player profile could not be verified. Please retry after the server is available.'),
        ));
      }
      return;
    }
    final doc = await userDocument.get();
    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['hasSeenTutorial'] == false) _showTutorial();
    }

    // Save the current FCM token only after the user profile document exists.
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await userDocument.set({
          'fcmToken': token,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('FCM token save failed: $e');
    }
    _fcmTokenRefreshSubscription?.cancel();
    _fcmTokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      try {
        await userDocument.set({
          'fcmToken': token,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('FCM token refresh save failed: $e');
      }
    });

    final tokenResult = await user.getIdTokenResult();
    final bool isAdmin = tokenResult.claims?['admin'] == true;
    if (isAdmin && !_welcomeShown && mounted) {
      _welcomeShown = true;
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2E1065), Color(0xFF1E1B4B)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.gold, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withOpacity(0.3),
                      blurRadius: 30,
                      spreadRadius: 5,
                    )
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.admin_panel_settings, size: 80, color: AppColors.gold),
                    const SizedBox(height: 16),
                    Text(
                      'ADMIN ACCESS GRANTED',
                      style: GoogleFonts.orbitron(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Welcome Commander! You have full control of the Arena.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text(
                          'ENTER CONTROL PANEL 👑',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      });
    }
  }

  void _showTutorial() async {
    if (_tutorialShown) return;
    _tutorialShown = true;
    final prefs = await SharedPreferences.getInstance();
    bool seen = prefs.getBool('seenTutorial') ?? false;

    if (!seen && mounted) {
      Future.delayed(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => Dialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sports_esports, size: 60, color: AppColors.cyan),
                  const SizedBox(height: 16),
                  Text(
                    'WELCOME TO BATTLE ARENA',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.orbitron(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.cyan,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTutorialStep('1', 'Add Coins', 'Go to Wallet and add Coins using UPI.'),
                  _buildTutorialStep('2', 'Join Match', 'Select a match, pick your slot, and enter your IGN.'),
                  _buildTutorialStep('3', 'Play & Win', 'Room ID & Pass unlock exactly 5 minutes before match. Play and win Coins!'),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cyan,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        await prefs.setBool('seenTutorial', true);
                        final user = FirebaseAuth.instance.currentUser;
                        if (user != null) {
                          await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                            'hasSeenTutorial': true
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text(
                        'GOT IT, LET\'S PLAY',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      });
    }
  }

  Widget _buildTutorialStep(String step, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.cyan,
            child: Text(
              step,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text(desc, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _checkSingleDeviceLogin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email?.toLowerCase() == AppConfig.adminEmail.toLowerCase()) return;

    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
    await userRef.update({'activeSessionId': _sessionId});

    userRef.snapshots().listen((snap) {
      if (snap.exists) {
        final data = snap.data()!;
        if (data['activeSessionId'] != null && data['activeSessionId'] != _sessionId && !_alertShown) {
          _alertShown = true;
          if (mounted) {
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => PopScope(
                canPop: false,
                child: AlertDialog(
                  backgroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.red, width: 2),
                  ),
                  title: const Row(
                    children: [
                      Icon(Icons.security, color: AppColors.red, size: 28),
                      SizedBox(width: 8),
                      Text(
                        'SECURITY ALERT 🔒',
                        style: TextStyle(
                          color: AppColors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  content: const Text(
                    'Your account has been logged in from another device. You have been logged out automatically to protect your account.',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  actions: [
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.red,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          FirebaseAuth.instance.signOut();
                        },
                        child: const Text(
                          'OK, UNDERSTOOD',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        }
      }
    });
  }

  Future<void> _checkForceUpdate() async {
    if (_updateShown) return;
    try {
      final configSnapshot = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('force_update')
          .get();

      if (!configSnapshot.exists) return;

      final config = configSnapshot.data() ?? <String, dynamic>{};
      final forceUpdate = config['force_update'] == true;
      final minimumVersion = (config['minimum_version'] ?? '').toString().trim();
      final downloadUrl = (config['download_url'] ?? AppConfig.downloadUrl).toString().trim();

      final packageInfo = await PackageInfo.fromPlatform();
      final belowMinimum = minimumVersion.isNotEmpty &&
          _isVersionBelow(packageInfo.version, minimumVersion);

      // force_update=true is a manual override for testing/urgent updates.
      // Otherwise, an update is mandatory when installed version < minimum_version.
      if (forceUpdate || belowMinimum) {
        _updateShown = true;
        if (!mounted) return;

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => PopScope(
            canPop: false,
            child: AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.cyan, width: 2),
              ),
              title: const Row(
                children: [
                  Icon(Icons.system_update, color: AppColors.cyan, size: 28),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'UPDATE REQUIRED',
                      style: TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              content: const Text(
                'A new version of Battle Arena is required. Please update the app to continue playing.',
                style: TextStyle(color: AppColors.textPrimary),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.cyan,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () => openExternalUrl(ctx, downloadUrl),
                    child: const Text(
                      'DOWNLOAD LATEST VERSION',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Force Update Check Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ConnectivityResult>>(
      stream: Connectivity().onConnectivityChanged,
      builder: (context, connectivitySnapshot) {
        bool isOffline = connectivitySnapshot.hasData &&
            connectivitySnapshot.data!.contains(ConnectivityResult.none);
        if (isOffline) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off, size: 80, color: AppColors.red),
                  const SizedBox(height: 20),
                  Text(
                    'NO INTERNET CONNECTION',
                    style: GoogleFonts.orbitron(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.red,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Please check your network and try again.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        final user = FirebaseAuth.instance.currentUser;

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('settings').doc('app').snapshots(),
          builder: (context, snap) {
            bool isMaintenance = false;
            int maintenanceEndTime = 0;

            if (snap.hasData && snap.data!.exists) {
              final data = snap.data!.data() as Map;
              isMaintenance = data['isMaintenance'] ?? false;
              maintenanceEndTime = (data['maintenanceEndTime'] as num?)?.toInt() ?? 0;
            }

            bool isAdmin = user?.email?.toLowerCase() == AppConfig.adminEmail.toLowerCase();

            if (isMaintenance && !isAdmin) {
              return MaintenanceScreen(endTime: maintenanceEndTime);
            }

            return StreamBuilder<DocumentSnapshot>(
              stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
              builder: (context, userSnap) {
                bool isBlocked = false;
                String blockReason = 'Suspicious activity detected.';
                if (userSnap.hasData && userSnap.data!.exists) {
                  final uData = userSnap.data!.data() as Map;
                  isBlocked = uData['isBlocked'] ?? false;
                  blockReason = uData['blockReason'] ?? 'Suspicious activity detected.';
                }

                if (isBlocked) {
                  return Scaffold(
                    backgroundColor: AppColors.background,
                    body: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.block, size: 80, color: AppColors.red),
                            const SizedBox(height: 20),
                            Text(
                              'ACCOUNT SUSPENDED',
                              style: GoogleFonts.orbitron(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.red,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Reason: $blockReason',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.orange,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'If you think this is a mistake, contact support.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 30),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
                              ),
                              onPressed: () => FirebaseAuth.instance.signOut(),
                              child: const Text(
                                'LOGOUT',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) => _checkForceUpdate());

                return PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, result) {
                    if (didPop) return;
                    final now = DateTime.now();
                    if (_lastBackPress == null ||
                        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
                      _lastBackPress = now;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Press back again to exit'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                      return;
                    }
                    SystemNavigator.pop();
                  },
                  child: Scaffold(
                    body: IndexedStack(index: _currentIndex, children: _pages),
                    bottomNavigationBar: BottomNavigationBar(
                      currentIndex: _currentIndex,
                      onTap: (index) => setState(() => _currentIndex = index),
                      backgroundColor: AppColors.surface,
                      selectedItemColor: AppColors.cyan,
                      unselectedItemColor: AppColors.textMuted,
                      type: BottomNavigationBarType.fixed,
                      items: const [
                        BottomNavigationBarItem(
                          icon: Icon(Icons.monetization_on),
                          label: 'Earn',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(Icons.emoji_events),
                          label: 'Leaderboard',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(Icons.sports_esports),
                          label: 'Home',
                        ),
                        BottomNavigationBarItem(
                          icon: Icon(Icons.grid_view),
                          label: 'Menu',
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class MaintenanceScreen extends StatefulWidget {
  final int endTime;
  const MaintenanceScreen({super.key, required this.endTime});
  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  Timer? _timer;
  Duration _timeLeft = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.endTime > 0) {
      _startTimer();
    }
  }

  void _startTimer() {
    _calculateTimeLeft();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _calculateTimeLeft());
    });
  }

  void _calculateTimeLeft() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final diff = widget.endTime - now;
    setState(() {
      _timeLeft = diff > 0 ? Duration(milliseconds: diff) : Duration.zero;
    });
    if (_timeLeft == Duration.zero && _timer != null) {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String hours = twoDigits(_timeLeft.inHours);
    String minutes = twoDigits(_timeLeft.inMinutes.remainder(60));
    String seconds = twoDigits(_timeLeft.inSeconds.remainder(60));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: widget.endTime <= 0
                ? [
                    Text(
                      'APP UNDER MAINTENANCE',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.orbitron(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                      ),
                    ),
                  ]
                : [
                    const Icon(Icons.construction, size: 80, color: AppColors.gold),
                    const SizedBox(height: 20),
                    Text(
                      'APP UNDER MAINTENANCE',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.orbitron(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'We are upgrading the arena. Please check back soon!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 30),
                    const Text('Back in:', style: TextStyle(fontSize: 16, color: Colors.white70)),
                    const SizedBox(height: 8),
                    Text(
                      '$hours:$minutes:$seconds',
                      style: GoogleFonts.orbitron(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: AppColors.cyan,
                      ),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GLOBAL TIME PARSER & ROOM TIMING HELPERS (STRICT)
// ============================================================================
DateTime? _parseMatchTime(String timeStr) {
  try {
    final now = DateTime.now();
    final lowerStr = timeStr.toLowerCase();
    final timeMatch = RegExp(r'(\d{1,2})[:.](\d{2})\s*([aApP][mM])?').firstMatch(timeStr);
    
    if (timeMatch == null) return null;
    
    int hour = int.parse(timeMatch.group(1)!);
    int minute = int.parse(timeMatch.group(2)!);
    String? period = timeMatch.group(3)?.toUpperCase();
    
    if (period == 'PM' && hour != 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    
    int daysToAdd = 0;
    
    if (lowerStr.contains('today') || lowerStr.contains('tonight')) {
      daysToAdd = 0;
    } else if (lowerStr.contains('tomorrow')) {
      daysToAdd = 1;
    } else {
      final days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
      for (int i = 0; i < days.length; i++) {
        if (lowerStr.contains(days[i])) {
          int targetDay = i + 1;
          int currentDay = now.weekday;
          daysToAdd = targetDay - currentDay;
          
          if (daysToAdd < 0) {
            daysToAdd += 7;
          } else if (daysToAdd == 0) {
            if (DateTime(now.year, now.month, now.day, hour, minute).isBefore(now)) {
              daysToAdd = 7;
            }
          }
          break;
        }
      }
    }
    
    final matchDate = now.add(Duration(days: daysToAdd));
    return DateTime(matchDate.year, matchDate.month, matchDate.day, hour, minute);
  } catch (e) {
    return null;
  }
}

DateTime? _matchScheduleDate(TournamentMatch match) {
  return match.scheduledAt ?? _parseMatchTime(match.matchTime);
}

bool _isMatchStarted(TournamentMatch match) {
  final matchTime = _parseMatchTime(match.matchTime);
  if (matchTime == null) return false;
  // Agar current time, match time se aage nikal gaya hai, toh match start ho chuka hai
  return DateTime.now().isAfter(matchTime);
}

bool _checkRoomTiming(TournamentMatch match) {
  if (match.status != 'UPCOMING' && match.status != 'ONGOING') return false;

  final matchTime = _parseMatchTime(match.matchTime);
  if (matchTime == null) return false;

  // Credentials unlock at exactly T-minus 5 minutes. Milliseconds avoid
  // inSeconds truncation, which could otherwise reveal them almost 1 second early.
  final remainingMilliseconds = matchTime.difference(DateTime.now()).inMilliseconds;
  return remainingMilliseconds <= const Duration(minutes: 5).inMilliseconds;
}

typedef MatchRoomUnlockBuilderCallback = Widget Function(BuildContext context, bool isUnlocked);

class MatchRoomUnlockBuilder extends StatefulWidget {
  final TournamentMatch match;
  final MatchRoomUnlockBuilderCallback builder;

  const MatchRoomUnlockBuilder({
    super.key,
    required this.match,
    required this.builder,
  });

  @override
  State<MatchRoomUnlockBuilder> createState() => _MatchRoomUnlockBuilderState();
}

class _MatchRoomUnlockBuilderState extends State<MatchRoomUnlockBuilder> {
  Timer? _unlockTimer;
  bool _isUnlocked = false;

  @override
  void initState() {
    super.initState();
    _refreshUnlockState();
  }

  @override
  void didUpdateWidget(covariant MatchRoomUnlockBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match.id != widget.match.id ||
        oldWidget.match.matchTime != widget.match.matchTime ||
        oldWidget.match.status != widget.match.status) {
      _refreshUnlockState();
    }
  }

  void _refreshUnlockState() {
    _unlockTimer?.cancel();
    final match = widget.match;
    final unlocked = _checkRoomTiming(match);
    if (mounted && _isUnlocked != unlocked) {
      setState(() => _isUnlocked = unlocked);
    } else {
      _isUnlocked = unlocked;
    }

    if (unlocked || (match.status != 'UPCOMING' && match.status != 'ONGOING')) return;
    final matchTime = _parseMatchTime(match.matchTime);
    if (matchTime == null) return;
    final unlockAt = matchTime.subtract(const Duration(minutes: 5));
    final delay = unlockAt.difference(DateTime.now());
    if (delay > Duration.zero) {
      _unlockTimer = Timer(delay, _refreshUnlockState);
    }
  }

  @override
  void dispose() {
    _unlockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _isUnlocked);
}

class MatchCountdownTimer extends StatefulWidget {
  final TournamentMatch match;
  const MatchCountdownTimer({super.key, required this.match});
  @override
  State<MatchCountdownTimer> createState() => _MatchCountdownTimerState();
}

class _MatchCountdownTimerState extends State<MatchCountdownTimer> {
  Timer? _timer;
  Duration _timeLeft = Duration.zero;
  bool _isInvalidTime = false;

  @override
  void initState() {
    super.initState();
    _calculateTimeLeft();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _calculateTimeLeft());
    });
  }

  @override
  void didUpdateWidget(covariant MatchCountdownTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match.matchTime != widget.match.matchTime) {
      _calculateTimeLeft();
    }
  }

  void _calculateTimeLeft() {
    final matchTime = _parseMatchTime(widget.match.matchTime);
    if (matchTime == null) {
      setState(() => _isInvalidTime = true);
      return;
    }
    final diff = matchTime.difference(DateTime.now());
    setState(() {
      _isInvalidTime = false;
      _timeLeft = diff.isNegative ? Duration.zero : diff;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isInvalidTime) {
      return const Text(
        'Invalid Time',
        style: TextStyle(color: AppColors.red, fontSize: 12),
      );
    }
    if (_timeLeft == Duration.zero) {
      return const Text(
        'STARTING SOON',
        style: TextStyle(
          color: AppColors.orange,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      );
    }
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return Text(
      'Starts: ${_timeLeft.inDays > 0 ? '${_timeLeft.inDays}d ' : ''}${twoDigits(_timeLeft.inHours.remainder(24))}h ${twoDigits(_timeLeft.inMinutes.remainder(60))}m ${twoDigits(_timeLeft.inSeconds.remainder(60))}s',
      style: const TextStyle(
        color: AppColors.gold,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  late final AnimationController _bannerShineController;
  final PageController _carouselController = PageController();
  int _currentCarouselIndex = 0;
  Timer? _autoSlideTimer;
  bool _showOnlyFree = false;

  final List<Map<String, String?>> _homeBanners = const [
    {'image': 'assets/home_screen_banner_01.png', 'link': AppConfig.youtubeUrl},
    {'image': 'assets/home_screen_banner_02.png', 'link': 'https://discord.gg/yBaY6ktH'},
    {'image': 'assets/home_screen_banner_03.png', 'link': AppConfig.whatsappChannelUrl},
    {'image': 'assets/home_screen_banner_04.png', 'link': 'https://www.instagram.com/official_battlearena/'},
    {'image': 'assets/home_screen_banner_05.png', 'link': 'https://t.me/the_battlearena_official'},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 1);
    _bannerShineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_carouselController.hasClients) return;
      final nextPage = _currentCarouselIndex + 1;
      if (nextPage >= _homeBanners.length) {
        _carouselController.jumpToPage(0);
      } else {
        _carouselController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _bannerShineController.dispose();
    _tabController.dispose();
    _carouselController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('matches')
          .where('status', whereIn: ['ONGOING', 'UPCOMING']).snapshots(),
      builder: (context, matchSnapshots) {
        final List<TournamentMatch> dynamicMatches = [];

        if (matchSnapshots.hasData) {
          for (var doc in matchSnapshots.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            
            if (data['isDeleted'] == true && data['status'] != 'RESULTED') continue;

            String currentStatus = data['status'] ?? 'UPCOMING';
            final matchTime = _parseMatchTime(data['matchTime'] ?? '');
            if (matchTime != null && DateTime.now().isAfter(matchTime) && currentStatus == 'UPCOMING') {
              // Cloudflare Cron performs the authoritative status transition.
              // The client only renders the locally derived state here.
              currentStatus = 'ONGOING';
            }

            final modeData = kGameModes.firstWhere(
              (m) => m.title == data['mode'],
              orElse: () => kGameModes.first,
            );

            dynamicMatches.add(TournamentMatch(
              id: doc.id,
              title: data['title'] ?? 'New Match',
              mode: data['mode'] ?? 'SOLO',
              map: data['map'] ?? 'Bermuda',
              version: data['version'] ?? 'FF MAX',
              banner: data['banner'] ?? modeData.banner,
              prizePool: (data['prizePool'] as num?)?.toInt() ?? 100,
              perKill: (data['perKill'] as num?)?.toInt() ?? 10,
              entryFee: (data['entryFee'] as num?)?.toInt() ?? 20,
              totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 48,
              filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0,
              matchTime: data['matchTime'] ?? 'Today, 10:00 PM',
              scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : null,
              status: currentStatus,
              roomId: data['roomId'] ?? 'TBD',
              roomPassword: data['roomPassword'] ?? 'TBD',
              isRoomRevealed: data['isRoomRevealed'] ?? false,
              resultNote: data['resultNote'] as String?,
            ));
          }
        }

        dynamicMatches.sort((a, b) {
          final tA = _parseMatchTime(a.matchTime);
          final tB = _parseMatchTime(b.matchTime);
          if (tA == null) return 1;
          if (tB == null) return -1;
          return tA.compareTo(tB);
        });

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            elevation: 0,
            titleSpacing: 10,
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cyan.withOpacity(0.35)),
                  ),
                  child: const Icon(Icons.support_agent_rounded, color: AppColors.cyan, size: 23),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Welcome to Battle Arena', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                      SizedBox(height: 2),
                      Text('PLAY • COMPETE • WIN', style: TextStyle(fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: AppColors.cyan)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (user != null)
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
                  builder: (context, snapshot) {
                    double total = 0.0;
                    if (snapshot.hasData && snapshot.data!.exists) {
                      final data = snapshot.data!.data() as Map<String, dynamic>;
                      total = (((data['depositBalance'] ?? 0) as num) +
                              ((data['winningBalance'] ?? 0) as num) +
                              ((data['systemBalance'] ?? 0) as num))
                          .toDouble();
                    }
                    return InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const WalletScreen()),
                      ),
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.gold.withOpacity(0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.monetization_on, color: AppColors.gold, size: 16),
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 65),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${total.toStringAsFixed(0)} C',
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.add_circle, color: AppColors.cyan, size: 14),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              IconButton(
                icon: const Icon(Icons.notifications_active_outlined, color: AppColors.textPrimary),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: AppColors.surfaceLight.withOpacity(0.5),
                  child: const Row(
                    children: [
                      Icon(Icons.campaign, color: AppColors.gold, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Welcome to Battle Arena! Room ID & Password unlock exactly 5 minutes before match. No emulators allowed!',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                LayoutBuilder(
                  builder: (context, constraints) {
                    // The supplied banner assets are 480x267/268. Match the
                    // viewport to that ratio so the full artwork is visible.
                    final bannerWidth = (constraints.maxWidth - 32).clamp(240.0, 900.0).toDouble();
                    final bannerHeight = bannerWidth * 268 / 480;
                    return SizedBox(
                      height: bannerHeight,
                      child: PageView.builder(
                        controller: _carouselController,
                        onPageChanged: (i) => setState(() => _currentCarouselIndex = i),
                        itemCount: _homeBanners.length,
                        itemBuilder: (context, index) {
                          final banner = _homeBanners[index];
                          return GestureDetector(
                            onTap: () {
                              if (banner['link'] != null && banner['link']!.isNotEmpty) {
                                openExternalUrl(context, banner['link']!);
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.cardBorder),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox.expand(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.asset(
                                        banner['image']!,
                                        fit: BoxFit.contain,
                                        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                                          if (wasSynchronouslyLoaded || frame != null) return child;
                                          return const PremiumShimmer();
                                        },
                                        errorBuilder: (_, __, ___) => Container(
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                                            ),
                                          ),
                                          child: const Center(
                                            child: Icon(Icons.sports_esports, size: 48, color: AppColors.cyan),
                                          ),
                                        ),
                                      ),
                                      AnimatedBuilder(
                                        animation: _bannerShineController,
                                        builder: (context, _) {
                                          final shineTop =
                                              -bannerHeight * 0.22 +
                                              (_bannerShineController.value * bannerHeight * 1.22);
                                          return IgnorePointer(
                                            child: Stack(
                                              children: [
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  top: shineTop,
                                                  height: bannerHeight * 0.22,
                                                  child: const DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin: Alignment.topCenter,
                                                        end: Alignment.bottomCenter,
                                                        colors: [
                                                          Colors.transparent,
                                                          Color(0x1AFFFFFF),
                                                          Colors.transparent,
                                                        ],
                                                        stops: [0.0, 0.5, 1.0],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _homeBanners.length,
                      (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _currentCarouselIndex == index ? 16 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: _currentCarouselIndex == index
                              ? AppColors.cyan
                              : AppColors.cardBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(width: 4, height: 18, color: AppColors.cyan),
                          const SizedBox(width: 8),
                          const Text(
                            'FEATURED GAME MODES',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                          ),
                        ],
                      ),
                      Text(
                        '${kGameModes.length} Modes',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: kGameModes.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 1.28,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemBuilder: (context, index) {
                      final mode = kGameModes[index];
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ModeContestsScreen(mode: mode)),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Container(color: Colors.black),
                                        Image.asset(
                                          mode.coverBanner,
                                          fit: BoxFit.contain,
                                          alignment: Alignment.center,
                                          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(
                                            color: AppColors.surfaceLight,
                                            child: const Center(
                                              child: Icon(Icons.gamepad, color: AppColors.cyan, size: 28),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mode.title,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: AppColors.textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          mode.subtitle,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textMuted,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Container(width: 4, height: 18, color: AppColors.gold),
                      const SizedBox(width: 8),
                      const Text(
                        'TOURNAMENT ARENA',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                      ),
                    ],
                  ),
                ),
                
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Text(
                        'Only Free Matches',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 24,
                        width: 40,
                        child: Switch(
                          value: _showOnlyFree,
                          activeColor: AppColors.cyan,
                          onChanged: (v) => setState(() => _showOnlyFree = v),
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: AppColors.cyan,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    labelColor: Colors.black,
                    unselectedLabelColor: AppColors.textSecondary,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    tabs: const [
                      Tab(text: '🔴 LIVE'),
                      Tab(text: '⏳ UPCOMING'),
                      Tab(text: '🏆 RESULTED'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                AnimatedBuilder(
                  animation: _tabController,
                  builder: (context, _) {
                    String filter = 'UPCOMING';
                    if (_tabController.index == 0) filter = 'ONGOING';
                    if (_tabController.index == 2) filter = 'RESULTED';
                    if (filter == 'RESULTED') {
                      return PagedResultedMatchesList(
                        freeOnly: _showOnlyFree,
                        shrinkWrap: true,
                      );
                    }

                    var matches = dynamicMatches.where((m) => m.status == filter).toList();
                    if (filter == 'RESULTED') {
                      matches.sort((a, b) {
                        final aTime = _matchScheduleDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
                        final bTime = _matchScheduleDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
                        return bTime.compareTo(aTime);
                      });
                    }
                    if (_showOnlyFree) {
                      matches = matches.where((m) => m.entryFee == 0).toList();
                    }

                    if (matches.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(
                          child: Text(
                            'No matches in this category right now',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: matches.length,
                      itemBuilder: (context, index) => TournamentMatchCard(match: matches[index]),
                    );
                  },
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PagedResultedMatchesList extends StatefulWidget {
  final GameModeItem? mode;
  final bool freeOnly;
  final bool shrinkWrap;

  const PagedResultedMatchesList({
    super.key,
    this.mode,
    this.freeOnly = false,
    this.shrinkWrap = false,
  });

  @override
  State<PagedResultedMatchesList> createState() => _PagedResultedMatchesListState();
}

class _PagedResultedMatchesListState extends State<PagedResultedMatchesList> {
  static const int _pageSize = 10;
  final List<TournamentMatch> _matches = [];
  QueryDocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadNextPage();
  }

  @override
  void didUpdateWidget(covariant PagedResultedMatchesList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode?.title != widget.mode?.title || oldWidget.freeOnly != widget.freeOnly) {
      _matches.clear();
      _lastDocument = null;
      _hasMore = true;
      _error = null;
      _loadNextPage();
    }
  }

  Future<void> _loadNextPage() async {
    if (_loading || !_hasMore) return;
    setState(() { _loading = true; _error = null; });
    try {
      while (_matches.length < _pageSize && _hasMore) {
        Query<Map<String, dynamic>> query = FirebaseFirestore.instance
            .collection('matches')
            .where('status', isEqualTo: 'RESULTED')
            .orderBy('scheduledAt', descending: true)
            .limit(_pageSize);
        if (_lastDocument != null) query = query.startAfterDocument(_lastDocument!);
        final page = await query.get();
        if (page.docs.isEmpty) {
          _hasMore = false;
          break;
        }
        _lastDocument = page.docs.last;
        if (page.docs.length < _pageSize) _hasMore = false;

        for (final doc in page.docs) {
          final data = doc.data();
          final modeData = kGameModes.firstWhere(
            (item) => item.title.toUpperCase() == (data['mode'] ?? '').toString().toUpperCase(),
            orElse: () => kGameModes.first,
          );
          final match = TournamentMatch(
            id: doc.id,
            title: data['title'] ?? '',
            mode: data['mode'] ?? '',
            map: data['map'] ?? '',
            version: data['version'] ?? 'FF MAX',
            banner: data['banner'] ?? modeData.banner,
            prizePool: (data['prizePool'] as num?)?.toInt() ?? 0,
            perKill: (data['perKill'] as num?)?.toInt() ?? 0,
            entryFee: (data['entryFee'] as num?)?.toInt() ?? 0,
            totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 48,
            filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0,
            matchTime: data['matchTime'] ?? '',
            scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : null,
            status: data['status'] ?? 'RESULTED',
            roomId: 'TBD',
            roomPassword: 'TBD',
            resultTime: data['resultTime'],
            resultNote: data['resultNote'],
          );
          if (widget.freeOnly && match.entryFee != 0) continue;
          if (widget.mode != null && !_matchBelongsToGameMode(match, widget.mode!)) continue;
          _matches.add(match);
          if (_matches.length >= _pageSize) break;
        }
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() { _error = e; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_matches.isEmpty && _loading) {
      return const Center(child: PremiumLoadingView(compact: true));
    }
    if (_matches.isEmpty && _error != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text('Results could not be loaded: $_error', style: const TextStyle(color: AppColors.textSecondary)),
      ));
    }
    if (_matches.isEmpty) {
      return const Center(child: Text('No resulted matches yet.', style: TextStyle(color: AppColors.textSecondary)));
    }

    return ListView.builder(
      shrinkWrap: widget.shrinkWrap,
      physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _matches.length + (_hasMore || _loading || _error != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _matches.length) {
          if (_error != null) {
            return TextButton(onPressed: _loadNextPage, child: const Text('RETRY LOADING RESULTS'));
          }
          if (_loading) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          return Center(child: TextButton.icon(
            onPressed: _loadNextPage,
            icon: const Icon(Icons.expand_more),
            label: const Text('LOAD NEXT 10 RESULTS'),
          ));
        }
        return TournamentMatchCard(match: _matches[index]);
      },
    );
  }
}

class ModeContestsScreen extends StatelessWidget {
  final GameModeItem mode;
  const ModeContestsScreen({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            mode.title.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 16),
          ),
          backgroundColor: AppColors.surface,
          bottom: const TabBar(
            indicatorColor: AppColors.cyan,
            labelColor: AppColors.cyan,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              Tab(text: 'ONGOING'),
              Tab(text: 'UPCOMING'),
              Tab(text: 'RESULTED'),
            ],
          ),
        ),
        body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('matches')
            .where('status', whereIn: ['ONGOING', 'UPCOMING']).snapshots(),
          builder: (context, matchSnapshots) {
            final List<TournamentMatch> allDynamicMatches = [];

            if (matchSnapshots.hasData) {
              for (var doc in matchSnapshots.data!.docs) {
                final data = doc.data() as Map<String, dynamic>;
                if (data['isDeleted'] == true && data['status'] != 'RESULTED') continue;

                final mData = kGameModes.firstWhere(
                  (g) => g.title == data['mode'],
                  orElse: () => kGameModes.first,
                );

                allDynamicMatches.add(TournamentMatch(
                  id: doc.id,
                  title: data['title'] ?? 'New Match',
                  mode: data['mode'] ?? 'SOLO',
                  map: data['map'] ?? 'Bermuda',
                  version: 'FF MAX',
                  banner: data['banner'] ?? mData.banner,
                  prizePool: (data['prizePool'] as num?)?.toInt() ?? 100,
                  perKill: (data['perKill'] as num?)?.toInt() ?? 10,
                  entryFee: (data['entryFee'] as num?)?.toInt() ?? 20,
                  totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 48,
                  filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0,
                  matchTime: data['matchTime'] ?? 'Today, 10:00 PM',
                  scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : null,
                  status: data['status'] ?? 'UPCOMING',
                  roomId: data['roomId'] ?? 'TBD',
                  roomPassword: data['roomPassword'] ?? 'TBD',
                  isRoomRevealed: data['isRoomRevealed'] ?? false,
                  resultNote: data['resultNote'] as String?,
                ));
              }
            }

            // Keep the original match-card banners inside each selected mode.
            // Firestore mode values can be stored as short codes (SOLO, DUO, CS1V1, etc.),
            // so match using the selected mode's known aliases as well as its title/banner.
            final myModeMatches = allDynamicMatches
                .where((match) => _matchBelongsToGameMode(match, mode))
                .toList();

            myModeMatches.sort((a, b) {
              final tA = _parseMatchTime(a.matchTime);
              final tB = _parseMatchTime(b.matchTime);
              if (tA == null) return 1;
              if (tB == null) return -1;
              return tA.compareTo(tB);
            });

            final ongoing = myModeMatches.where((m) => m.status == 'ONGOING').toList();
            final upcoming = myModeMatches.where((m) => m.status == 'UPCOMING').toList();

            return TabBarView(
              children: [
                _buildMatchList(ongoing, 'No ongoing matches for this mode.'),
                _buildMatchList(upcoming, 'No upcoming matches for this mode.'),
                PagedResultedMatchesList(mode: mode),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMatchList(List<TournamentMatch> matches, String emptyMsg) {
    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            emptyMsg,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      itemBuilder: (ctx, i) => TournamentMatchCard(match: matches[i]),
    );
  }
}

class TournamentMatchCard extends StatelessWidget {
  final TournamentMatch match;
  const TournamentMatchCard({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final progress = match.totalSlots > 0 ? (match.filledSlots / match.totalSlots) : 0.0;
    final int slotsLeft = match.totalSlots - match.filledSlots;
    final bool isResulted = match.status == 'RESULTED';
    final bool isCancelled = match.status == 'CANCELLED';
    final bool isStarted = _isMatchStarted(match); // 🔥 Entry Lock Check

    Color progressColor = AppColors.green;
    if (progress >= 0.8) {
      progressColor = AppColors.red;
    } else if (progress >= 0.5) {
      progressColor = AppColors.orange;
    }

    return MatchRoomUnlockBuilder(
      match: match,
      builder: (context, isRoomVisible) => StreamBuilder<DocumentSnapshot>(
      stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
      builder: (context, userSnap) {
        bool isJoined = false;
        if (userSnap.hasData && userSnap.data!.exists) {
          isJoined = List.from((userSnap.data!.data() as Map)['joinedMatches'] ?? []).contains(match.id);
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => (isResulted || isCancelled)
                      ? MatchResultDetailScreen(match: match)
                      : MatchDetailScreen(match: match),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            match.banner,
                            fit: BoxFit.cover,
                            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                                ),
                              ),
                              child: const Center(
                                child: Icon(Icons.sports_esports, size: 40, color: AppColors.cyan),
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black.withOpacity(0.85)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          match.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.rajdhani(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.textPrimary, height: 1.05),
                        ),
                        const SizedBox(height: 5),
                        Row(children: [
                          const Icon(Icons.schedule_rounded, size: 14, color: AppColors.cyan),
                          const SizedBox(width: 6),
                          Expanded(child: Text('Match time: ${match.matchTime}', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600))),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildStatPill('PRIZE POOL', '${match.prizePool} Coins', AppColors.gold),
                            _buildStatPill('PER KILL', '${match.perKill} Coins', AppColors.cyan),
                            _buildStatPill('ENTRY FEE', match.entryFee == 0 ? 'FREE' : '${match.entryFee} Coins', AppColors.green),
                          ],
                        ),
                        const SizedBox(height: 12),

                        if (!isResulted && !isCancelled) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progress.clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: AppColors.surfaceLight,
                              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Spots: ${match.filledSlots}/${match.totalSlots}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                slotsLeft > 0 ? 'Only $slotsLeft Spots Left' : 'Only 0 Spots Left',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: progressColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: (isJoined && isRoomVisible) ? AppColors.green : AppColors.orange,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Start: ${match.matchTime}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (match.status == 'UPCOMING') MatchCountdownTimer(match: match),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                const Divider(color: AppColors.cardBorder, height: 1),
                                const SizedBox(height: 8),
                                Text(
                                  !isJoined
                                      ? 'Room details unlock for joined players only.'
                                      : (isRoomVisible
                                          ? 'Open Match Details to securely retrieve room credentials.'
                                          : 'Room ID & Password unlock 5 minutes before match start.'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.orange,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),

                        if (isCancelled)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.red),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.cancel, color: AppColors.red, size: 20),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Match Cancelled. Coins Refunded.',
                                    style: TextStyle(color: AppColors.red, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (isResulted)
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.gold.withOpacity(0.4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.emoji_events, color: AppColors.gold, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Winner: ${match.winner ?? 'Announced'}',
                                    style: const TextStyle(
                                      color: AppColors.gold,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (!isResulted && !isCancelled)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: AppColors.cardBorder),
                                    foregroundColor: AppColors.textPrimary,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => MatchDetailScreen(match: match)),
                                  ),
                                  child: const Text('MATCH RULES'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isJoined
                                        ? AppColors.green.withOpacity(0.18)
                                        : ((slotsLeft <= 0 || isStarted) ? Colors.grey : AppColors.cyan),
                                    foregroundColor: isJoined ? AppColors.green : Colors.black,
                                    disabledBackgroundColor: isJoined
                                        ? AppColors.green.withOpacity(0.18)
                                        : Colors.grey,
                                    disabledForegroundColor: isJoined ? AppColors.green : Colors.black,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: (isJoined || slotsLeft <= 0 || isStarted)
                                      ? null
                                      : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (_) => SelectPositionScreen(match: match)),
                                          ),
                                  child: Text(
                                    isJoined
                                        ? 'ALREADY JOINED'
                                        : (slotsLeft <= 0
                                            ? 'JOINING FULL'
                                            : (isStarted ? 'ENTRY CLOSED' : 'JOIN MATCH')),
                                    style: const TextStyle(fontWeight: FontWeight.w900),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _buildStatPill(String title, String val, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
        Text(val, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}

// ============================================================================
// PART 4 of 5: MATCH DETAIL, SLOT SELECTION, WALLET & ADMIN PANEL
// ============================================================================

// Match-specific official rules supplied by the Battle Arena administrator.
// Kept in the Flutter client for display; changing these does not alter server policy.
String _officialRulesForMatch(TournamentMatch match) {
  final banner = match.banner.toLowerCase();
  final title = '${match.title} ${match.mode}'.toLowerCase();
  if (banner.contains('banner_01') || title.contains('solo survival')) return r'''®BATTLE ARENA✓ — FULL MAP OFFICIAL RULES

TEAMING & UNREGISTERED PLAYERS
• Teaming with other players is strictly prohibited.
• Inviting unregistered players is strictly prohibited.
• Violation: PERMANENT BAN — NO PENALTY OPTION, NO SECOND CHANCE.
• Unregistered players entering the room will be DIRECTLY KICKED.

CHARACTER RULES
• RYDEN — BANNED
• HORSE — BANNED
• Using Ryden or Horse = ₹50 PENALTY.
• Repeated violations may result in a PERMANENT BAN.

SCREEN RECORDING REQUIREMENTS
• Phone screen recording MUST remain ON from the moment you join the room until the match ends.
• Recording must cover the entire match without cuts.
• If recording is requested and you cannot provide it: NO PRIZE / NO REFUND.
• Keep the recording available for verification.

ROOM SETTINGS
• Revival: OFF
• Gun Attributes: ON/OFF (As Announced Before the Match)
• PC Emulator: NOT ALLOWED
• Tablets/iPads: NOT ALLOWED
• Only FREE FIRE MAX is allowed.

GUN RULES
• Double Vector (2 Vectors): NOT ALLOWED
• M79 Launcher: NOT ALLOWED
• All other guns are allowed.

VEHICLE RULES
• All vehicles are allowed.

REQUIREMENTS BEFORE JOINING
• Free Fire ID Level: 40+
• Headshot Rate: 70% or below (BR Career Only)

NAME RULES & SUBMISSION
• Stylish names are allowed in the custom room, but enter your name in a simple keyboard font while booking.
• The name entered during booking must be searchable and identifiable in-game.
• Stylish or symbolic names that cannot be found during verification may result in a KICK.
• Example: "suraj" — Allowed for booking.
• Incorrect or unsearchable name = NO PRIZE / NO REFUND.
• Enter your Free Fire in-game name (IGN) in a simple font.
• DO NOT enter your FF UID. Enter only the name associated with your in-game account.

CHAT BEHAVIOUR
• Abusing other players in room chat = INSTANT KICK.

FAIR GAMEPLAY
• Exploiting bugs, using glitches, and teaming with opponents are strictly prohibited.
• Any violation may result in strict action.

KICKED / ROOM FULL — REFUND POLICY
• Refunds will be considered only when valid proof is provided.
• Required proof: Phone screen recording covering the room-joining process or the relevant incident.
• Without valid proof = NO REFUND.

IDP (ID & PASSWORD) RULE
• Room ID and Password will be released on the ®BATTLE ARENA✓ app first.
• Do not depend only on notifications.
• If you miss the IDP because you were waiting for a notification, ®BATTLE ARENA✓ is not responsible and NO REFUND will be provided.

MISSED MATCH
• Failure to join the room on time = NO REFUND.

CHEATING COMPLAINT
• If you suspect cheating, capture valid proof immediately.
• Report the issue to customer support within 30 minutes of the incident.

FINAL NOTICE
All players are responsible for reading and following the rules before joining a match. Violations may result in penalties, kicks, disqualification, or permanent bans, depending on the offence.

®BATTLE ARENA✓ — WHERE SKILL MEETS COMPETITION.''';
  if (banner.contains('banner_02') || title.contains('duo br')) return r'''®BATTLE ARENA✓ — FULL MAP OFFICIAL RULES

TEAMING & UNREGISTERED PLAYERS
• Teaming with other players is strictly prohibited.
• Inviting unregistered players is strictly prohibited.
• Violation: PERMANENT BAN — NO PENALTY OPTION, NO SECOND CHANCE.
• Unregistered players entering the room will be DIRECTLY KICKED.

CHARACTER RULES
• RYDEN — BANNED
• HORSE — BANNED
• Using Ryden or Horse = ₹50 PENALTY.
• Repeated violations may result in a PERMANENT BAN.

SCREEN RECORDING REQUIREMENTS
• Phone screen recording MUST remain ON from the moment you join the room until the match ends.
• Recording must cover the entire match without cuts.
• If recording is requested and you cannot provide it: NO PRIZE / NO REFUND.
• Keep the recording available for verification.

ROOM SETTINGS
• Revival: OFF
• Gun Attributes: ON/OFF (As Announced Before the Match)
• PC Emulator: NOT ALLOWED
• Tablets/iPads: NOT ALLOWED
• Only FREE FIRE MAX is allowed.

GUN RULES
• Double Vector (2 Vectors): NOT ALLOWED
• M79 Launcher: NOT ALLOWED
• All other guns are allowed.

VEHICLE RULES
• All vehicles are allowed.

REQUIREMENTS BEFORE JOINING
• Free Fire ID Level: 40+
• Headshot Rate: 70% or below (BR Career Only)

NAME RULES & SUBMISSION
• Stylish names are allowed in the custom room, but enter your name in a simple keyboard font while booking.
• The name entered during booking must be searchable and identifiable in-game.
• Stylish or symbolic names that cannot be found during verification may result in a KICK.
• Example: "suraj" — Allowed for booking.
• Incorrect or unsearchable name = NO PRIZE / NO REFUND.
• Enter your Free Fire in-game name (IGN) in a simple font.
• DO NOT enter your FF UID. Enter only the name associated with your in-game account.

CHAT BEHAVIOUR
• Abusing other players in room chat = INSTANT KICK.

FAIR GAMEPLAY
• Exploiting bugs, using glitches, and teaming with opponents are strictly prohibited.
• Any violation may result in strict action.

KICKED / ROOM FULL — REFUND POLICY
• Refunds will be considered only when valid proof is provided.
• Required proof: Phone screen recording covering the room-joining process or the relevant incident.
• Without valid proof = NO REFUND.

IDP (ID & PASSWORD) RULE
• Room ID and Password will be released on the ®BATTLE ARENA✓ app first.
• Do not depend only on notifications.
• If you miss the IDP because you were waiting for a notification, ®BATTLE ARENA✓ is not responsible and NO REFUND will be provided.

MISSED MATCH
• Failure to join the room on time = NO REFUND.

CHEATING COMPLAINT
• If you suspect cheating, capture valid proof immediately.
• Report the issue to customer support within 30 minutes of the incident.

FINAL NOTICE
All players are responsible for reading and following the rules before joining a match. Violations may result in penalties, kicks, disqualification, or permanent bans, depending on the offence.

®BATTLE ARENA✓ — WHERE SKILL MEETS COMPETITION.''';
  if (banner.contains('banner_03') || title.contains('lone wolf 10')) return r'''®BATTLE ARENA✓ — LONE WOLF OFFICIAL MATCH RULES

INSTRUCTIONS BEFORE JOINING
• Mode: Lone Wolf
• Ryden: BANNED in all modes
• All rules are mandatory and must be followed strictly.

REFUND & REMATCH POLICY
• If the host creates the wrong room, a refund/rematch is allowed ONLY if you exit during Round 1.
• If you play the full match and lose → NO REFUND / NO REMATCH.
• Refund/rematch is allowed only before or during Round 1.

ELIGIBILITY REQUIREMENTS
• Minimum Free Fire MAX ID Level: 40+
• Mobile players only (No emulators/PC).
• CS Career Headshot Rate must not exceed 70%.

JOINING INSTRUCTIONS
• Enter your EXACT Free Fire MAX IGN during registration.
• Name change after registration is NOT ALLOWED.
• IGN mismatch with your in-game name = DISQUALIFICATION.
• Room ID & Password will be shared 3–10 minutes before the match.
• IDP may be delayed by 5–6 minutes. Please wait patiently.
• You must check IDP YOURSELF in the ®BATTLE ARENA✓ app.
• ®BATTLE ARENA✓ is not responsible for missed matches due to notification issues.

ROOM SETTINGS
• Character Skills: YES/NO (As Announced)
• Gun Attributes: YES/NO (As Announced)
• Limited Ammo: YES

PROHIBITED ACTIVITIES
• Panels/Hacks/Third-Party Apps
• Teaming with opponents
• Inviting unregistered players
• Any violation may result in STRICT ACTION.

GAMEPLAY & SCREEN RECORDING
• Full screen recording is MANDATORY from joining the room until the match ends.
• Game Replay is NOT ACCEPTED. Only LIVE SCREEN RECORDING is valid proof.
• No valid recording = BLACKLIST/DISQUALIFICATION.
• Save your recording for a MINIMUM of 24 HOURS. After 24 hours, you may delete the recording.

REPORTING & SUPPORT
• Telegram Support: playt24chat
• Alternatively, use the Contact Us section in the ®BATTLE ARENA✓ app.

IMPORTANT NOTES
• Rule violations may result in PENALTIES/NO REWARDS/PERMANENT BAN.
• Failure to join after receiving ID & Password = NO REFUND.
• Using suspicious or banned modifications = INSTANT BAN.
• If the host delays, wait 5–6 minutes before raising a concern.

OFFICIAL NOTICE
All rules are managed and may be modified by ®BATTLE ARENA✓ app administration. Players must check the latest rules before joining a match.''';
  if (banner.contains('banner_04') || title.contains('onetap')) return r'''®BATTLE ARENA✓ — CS ONETAP OFFICIAL COMPETITIVE RULES

MATCH INFORMATION
• Mode: CS OneTap
• Category: Competitive Match

ALLOWED GUNS
• M1887
• Desert Eagle
• Woodpecker
• SPAS12
• M1014 (Without Chip)
• No other weapons are allowed.

WRONG ROOM / MATCH REPLAY POLICY
• If the host creates the wrong room, a replay is allowed only if you back out during Round 1.
• If you play Round 2 or any subsequent round and lose, NO REFUND / NO REMATCH.
• Refunds and rematches apply only before or during Round 1.
• ID & Password (IDP) may be delayed by 5–6 minutes. Please wait patiently before raising any concern.

ROOM SETTINGS
• Rounds: 7
• Character Skills: OFF
• Gun Attributes: OFF
• Allowed Devices: Mobile Only
• Emulators/PC: NOT ALLOWED

GAMEPLAY RULES
• Zone Pack: NOT ALLOWED
• Healing Battle: NOT ALLOWED
• Glue Wall Break: ALLOWED
• Glue Wall Height: ALLOWED
• Firing Fist at Walls/Containers to Hide Face: NOT ALLOWED
• Roof Height: NOT ALLOWED
• Container Height: ALLOWED

STRICT ANTI-DELAY RULE
• Avoiding fights and intentionally holding until the last zone is STRICTLY PROHIBITED.
• Players must engage properly and maintain active gameplay.
• Hiding, avoiding fights, or intentionally delaying the match is not allowed.
• First Offence: ₹100 PENALTY
• Repeat Offence: PERMANENT BAN

CHEATING & BAN POLICY
• Hacks, Panels/Mod Tools, Glitches/Exploits, Bugs/Game Manipulation = INSTANT DISQUALIFICATION / PERMANENT BAN.

DPI, MACRO & THIRD-PARTY TOOLS
• Increasing or modifying DPI on your phone is STRICTLY PROHIBITED.
• Using macro tools on Android or iPhone is STRICTLY PROHIBITED.
• Using third-party applications or external tools is STRICTLY PROHIBITED.
• Using external helper tools to increase sensitivity or gain a gameplay advantage is STRICTLY PROHIBITED.
• Players must use only their phone's built-in/default DPI settings. Do not modify, increase, or boost DPI in any way.
• Violation = INSTANT BAN, NO WARNING, NO SECOND CHANCE.

GAMEPLAY RECORDING
• Full-screen recording is MANDATORY for every player.
• Start recording BEFORE joining the room and record the entire gameplay.
• Keep the recording saved for at least 24 HOURS.
• Provide your POV whenever requested by ®BATTLE ARENA✓.
• Keep the recording available even after withdrawal.
• Submit the recording as proof whenever required during a dispute.
• POV may be requested at any time, including after the match or withdrawal.

OFFICIAL NOTICE
All rules, policies, penalties, and gameplay conditions are officially managed by ®BATTLE ARENA✓ and may be modified whenever required. Players are responsible for reading and understanding the latest rules before joining a match.

®BATTLE ARENA✓ — COMPETITIVE GAMING & EARNING.''';
  if (banner.contains('banner_05') || title.contains('clash squad 1v1')) return r'''®BATTLE ARENA✓ — CLASH SQUAD OFFICIAL RULES
BANNED CHARACTERS: RYDEN & DIMITRI

INSTRUCTIONS BEFORE JOINING
• Read and understand all rules before joining a match.
• All rules are mandatory and must be followed strictly.

REFUND & REMATCH POLICY
• If the host creates the room incorrectly, you must BACK OUT DURING ROUND 1 ONLY.
• Only then are you eligible for a REFUND / REMATCH.
• Backing out after Round 2 or after match completion = NO REFUND.

ROOM SETTINGS
• Character Skills: ON/OFF (As Announced)
• Gun Attributes: ON/OFF (As Announced)
• Limited Ammo: OFF
• Rounds: 7
• Coins: 9950

STRICTLY PROHIBITED
• Hacks/Panels/Third-Party Tools
• Unregistered Players
• Grenades/Smoke/Flash/Freeze Grenades
• Double Vector
• Zone Pack
• Roof Height: NOT ALLOWED
• Container Height: ALLOWED
• Observatory Height: ALLOWED

GAMEPLAY RECORDING
• POV screen recording is MANDATORY for all players.
• Replay files are NOT ACCEPTED.
• Blacklisted players must record the FULL MATCH WITHOUT CUTS.
• Save your recording for a MINIMUM OF 24 HOURS.
• POV may be requested even after withdrawal.
• Failure to provide valid proof = NO REWARD / NO ARGUMENT.

ELIGIBILITY REQUIREMENTS
• Free Fire ID Level: 40+
• Mobile players only (No PC/Emulators).
• CS Career Headshot Rate: Below 70%.

JOINING & ID PASSWORD RULES
• Enter your CORRECT FF MAX IGN during registration.
• Check Room ID & Password ONLY IN THE ®BATTLE ARENA✓ APP.
• Do not depend on notifications.

ID & PASSWORD TIMING
• Example Match Time: 10:00 AM
• ID & Password will be shared between 9:55 AM and 10:05 AM.
• The match will start within 5 minutes after ID & Password are shared.
• IDP shared at 9:58 AM → Match starts around 10:03 AM.
• IDP shared at 10:05 AM → Match starts around 10:10 AM.
• Late joining = NO REFUND.

IMPORTANT NOTES
• Rule violations may result in NO REWARD / PERMANENT BAN.
• Abusive behaviour may result in a PENALTY.
• Multiple violations may result in STRICTER PENALTIES.
• All rules are managed and may be modified by the ®BATTLE ARENA✓ app administration.

®BATTLE ARENA✓ — INDIA'S MOST TRUSTED GAMING & EARNING PLATFORM.''';
  if (banner.contains('banner_06') || title.contains('headshot')) return r'''®BATTLE ARENA✓ — LONE WOLF HEADSHOT OFFICIAL MATCH RULES
Mode: Lone Wolf Headshot
Ryden Banned: All Modes
All rules are mandatory and must be followed strictly.

REFUND & REMATCH NOTICE
• If the host creates the wrong room, a refund or rematch will be allowed ONLY if you back out of the room during Round 1.
• If you play the full match and lose → NO REFUND / NO REMATCH.
• Refunds or rematches are allowed only before or during Round 1.

ELIGIBILITY
• Free Fire ID Level 40 or above is mandatory.
• Mobile players only. Emulators / PC are NOT ALLOWED.
• CS Career Headshot Rate must not exceed 70%.

JOINING INSTRUCTIONS
• Enter your correct FF MAX account name during registration.
• Name changes after submission are NOT ALLOWED.
• Your registered name must match your in-game name. Mismatch → DISQUALIFICATION.
• Room ID and Password will be shared 3–10 minutes before the match.
• IDP (ID & Password) may be delayed by 5–6 minutes. Please wait patiently.
• Check the IDP directly in the app.
• If you miss the match because you rely on notifications, ®BATTLE ARENA✓ will not be responsible.

ROOM SETTINGS
• Character Skills: OFF
• Gun Attributes: OFF
• Limited Ammo: YES
• Headshot Mode: ON

PROHIBITED ACTIVITIES
• Panels, hacks, and third-party applications are strictly prohibited.
• Teaming with opponents is NOT ALLOWED.
• Inviting unregistered players is NOT ALLOWED.
• Firing fists at walls or containers to hide your face is NOT ALLOWED.
• Avoiding fights or intentionally delaying gameplay is NOT ALLOWED.
• Rule violations may result in penalties, disqualification, or a permanent ban.

GAMEPLAY & RECORDING REQUIREMENTS
• Full phone screen recording is MANDATORY from room joining until the match ends.
• Game Replay will NOT be accepted as proof.
• Only LIVE SCREEN RECORDING will be considered valid proof.
• Players without valid recordings may face BLACKLISTING or DISQUALIFICATION.
• Save your full screen recording for at least 24 HOURS after the match.
• You may delete the recording after 24 hours unless it has been requested for verification.

REPORTING HACKERS OR ISSUES
• Report hackers through the official Telegram support: playt24chat
• You can also use the Contact Us section in the ®BATTLE ARENA✓ app for assistance or reporting.

IMPORTANT NOTES
• Rule violations may result in PENALTIES, NO REWARDS, or PERMANENT ACCOUNT BANS.
• Failure to join after receiving the Room ID and Password = NO REFUND.
• Using suspicious or banned modifications = IMMEDIATE BAN.
• If the host delays, wait up to 5–6 minutes before raising a concern.

ALL RULES ARE OFFICIALLY MANAGED AND MAY BE MODIFIED BY ®BATTLE ARENA✓.
®BATTLE ARENA✓ — WHERE SKILL MEETS COMPETITION.''';
  if (banner.contains('banner_07') || title.contains('clash squad 2v2')) return r'''®BATTLE ARENA✓ — CLASH SQUAD OFFICIAL RULES
RYDEN — BANNED
DIMITRI — BANNED
HEALING BATTLE / ZONE PACK / AVOIDING FIGHTS — STRICTLY PROHIBITED

INSTRUCTIONS BEFORE JOINING
• Read all rules carefully before joining.
• All rules are mandatory and must be followed strictly.

REFUND & REMATCH POLICY
• If the host creates the room incorrectly, you must BACK OUT DURING ROUND 1 ONLY.
• Only then are you eligible for a REFUND / REMATCH.
• Backing out after Round 2 or after match completion = NO REFUND.

ROOM SETTINGS
• Character Skills: ON/OFF (As Announced)
• Gun Attributes: ON/OFF (As Announced)
• Limited Ammo: OFF
• Rounds: 7
• Coins: 9950

STRICTLY PROHIBITED
• Hacks/Panels/Third-Party Tools
• Unregistered Players
• Grenades/Smoke/Flash/Freeze Grenades
• Double Vector
• Zone Pack
• Healing Battle
• Intentionally Avoiding Fights
• Roof Height: NOT ALLOWED
• Container Height: ALLOWED
• Observatory Height: ALLOWED

GAMEPLAY RECORDING
• POV screen recording is MANDATORY for all players.
• Replay files are NOT ACCEPTED.
• Blacklisted players must record the FULL MATCH WITHOUT CUTS.
• Save your recording for a MINIMUM OF 24 HOURS.
• POV may be requested even after withdrawal.
• Failure to provide valid proof = NO REWARD / NO ARGUMENT.

ELIGIBILITY REQUIREMENTS
• Free Fire ID Level: 40+
• Mobile Players Only (No PC/Emulators)
• CS Career Headshot Rate: Below 70%

JOINING & ID PASSWORD RULES
• Enter your CORRECT FF MAX IGN during registration.
• Check Room ID & Password ONLY IN THE ®BATTLE ARENA✓ APP.
• Do NOT depend on notifications.

ID & PASSWORD TIMING
• Example Match Time: 10:00 AM
• ID & Password will be shared between 9:55 AM – 10:05 AM.
• The room will start within 5 minutes after ID & Password are shared.
• IDP shared at 9:58 AM → Match starts around 10:03 AM.
• IDP shared at 10:05 AM → Match starts around 10:10 AM.
• Late joining = NO REFUND.

IMPORTANT NOTES
• Rule violations may result in NO REWARD / PERMANENT BAN.
• Abusive behaviour may result in a PENALTY.
• Multiple violations may result in STRICTER PENALTIES.
• All rules are managed and may be modified by the ®BATTLE ARENA✓ app administration.

®BATTLE ARENA✓ — INDIA'S MOST TRUSTED GAMING & EARNING PLATFORM.''';
  if (banner.contains('banner_08') || title.contains('free match')) return r'''®BATTLE ARENA✓ — FREE MATCH RULES

ID & PASSWORD WILL BE SHOWN ON WHATSAPP CHANNEL
Tap the ID & PASSWORD link below to open our official WhatsApp Channel.

ID & PASSWORD
Room ID & Password will be shared on our WhatsApp Channel at 10:00 PM SHARP.

FOLLOW OUR WHATSAPP CHANNEL
Stay connected and be ready before match time.

FIRST COME, FIRST SERVED
Only players who secure a slot in the room will be able to participate.

NO HIDDEN CHARGES
Entry is completely FREE. No hidden charges.

ONLY ONE RULE — MANDATORY SCREEN RECORDING
Phone screen recording MUST remain ON from the moment you join the room until the match ends.
No recording = NO VALID PROOF.

®BATTLE ARENA✓ — WHERE SKILL MEETS COMPETITION.''';
  return 'Please read the match information and follow all instructions announced by the Battle Arena administration.';
}

Widget _buildOfficialRulesCard(BuildContext context, TournamentMatch match) {
  final isFreeMatch = match.banner.toLowerCase().contains('banner_08') || match.title.toLowerCase().contains('free match');
  final rules = _officialRulesForMatch(match);
  final lines = rules.split('\n');
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.cardBorder),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.16), blurRadius: 16, offset: const Offset(0, 6))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.verified_user_outlined, color: AppColors.cyan, size: 19), const SizedBox(width: 9), Expanded(child: Text('OFFICIAL MATCH POLICY', style: GoogleFonts.orbitron(color: AppColors.cyan, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.0))) ]),
      const SizedBox(height: 13),
      ...lines.map((line) {
        final t = line.trim();
        if (t.isEmpty) return const SizedBox(height: 8);
        final heading = !t.startsWith('•') && (t == t.toUpperCase()) && t.length < 75;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(t, style: TextStyle(
            color: heading ? AppColors.gold : AppColors.textSecondary,
            fontSize: heading ? 12 : 12.5,
            height: 1.45,
            fontWeight: heading ? FontWeight.w800 : FontWeight.w500,
            letterSpacing: heading ? 0.35 : 0.05,
          )),
        );
      }),
      if (isFreeMatch) ...[
        const Divider(color: AppColors.cardBorder, height: 24),
        InkWell(
          onTap: () => openExternalUrl(context, AppConfig.whatsappChannelUrl),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFF25D366).withOpacity(0.10), borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0xFF25D366).withOpacity(0.55))),
            child: const Row(children: [Icon(Icons.chat, color: Color(0xFF25D366), size: 19), SizedBox(width: 9), Expanded(child: Text('ID & PASSWORD — OPEN WHATSAPP CHANNEL', style: TextStyle(color: Color(0xFF25D366), fontWeight: FontWeight.w800, fontSize: 11.5))), Icon(Icons.open_in_new, color: Color(0xFF25D366), size: 16)]),
          ),
        ),
      ],
    ]),
  );
}

class MatchDetailScreen extends StatelessWidget {
  final TournamentMatch match;
  const MatchDetailScreen({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final int slotsLeft = match.totalSlots - match.filledSlots;
    final bool isStarted = _isMatchStarted(match); // 🔥 Entry Lock Check

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('matches').doc(match.id).snapshots(),
      builder: (context, matchSnap) {
        final currentMatch = (matchSnap.hasData && matchSnap.data!.exists)
            ? applyMatchOverrides(match, matchSnap.data!.data() as Map<String, dynamic>)
            : match;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: Text(currentMatch.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), backgroundColor: AppColors.surface),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset(currentMatch.banner, fit: BoxFit.cover, frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(color: AppColors.surfaceLight)),
                    Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withOpacity(0.8)]))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(currentMatch.title, style: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.cyan)),
                      const SizedBox(height: 6),
                      Text('Map: ${currentMatch.map} • Mode: ${currentMatch.mode} • Version: ${currentMatch.version}', style: const TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildCol('Prize Pool', '${currentMatch.prizePool} Coins', AppColors.gold), _buildCol('Per Kill', '${currentMatch.perKill} Coins', AppColors.cyan), _buildCol('Entry Fee', currentMatch.entryFee == 0 ? 'FREE' : '${currentMatch.entryFee} Coins', AppColors.green)])),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
                        child: MatchRoomUnlockBuilder(
                          match: currentMatch,
                          builder: (roomContext, isRoomVisible) => StreamBuilder<DocumentSnapshot>(
                          stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
                          builder: (ctx, snap) {
                            bool isJoined = false;
                            if (snap.hasData && snap.data!.exists) { isJoined = List.from((snap.data!.data() as Map)['joinedMatches'] ?? []).contains(currentMatch.id); }
                            bool showCredentials = isJoined && isRoomVisible;
                            final bool isLiveSpectate = currentMatch.status == 'ONGOING' && !isJoined;

                            if (isLiveSpectate) {
                              return SizedBox(
                                width: double.infinity,
                                child: Column(children: [
                                  const Text('MATCH IS LIVE', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1)),
                                  const SizedBox(height: 10),
                                  SizedBox(width: double.infinity, child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                                    onPressed: () => openExternalUrl(context, AppConfig.youtubeUrl),
                                    icon: const Icon(Icons.play_circle_fill), label: const Text('SPECTATE', style: TextStyle(fontWeight: FontWeight.w900)),
                                  )),
                                ]),
                              );
                            }

                            return Column(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Match Start: ${currentMatch.matchTime}',
                                      maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.bold)),
                                    if (currentMatch.status == 'UPCOMING') ...[
                                      const SizedBox(height: 5),
                                      Align(alignment: Alignment.centerLeft,
                                        child: MatchCountdownTimer(match: currentMatch)),
                                    ],
                                  ],
                                ),
                                const Divider(color: AppColors.cardBorder),
                                Row(children: [Icon(showCredentials ? Icons.vpn_key : Icons.lock, color: showCredentials ? AppColors.cyan : AppColors.orange, size: 20), const SizedBox(width: 8), Text(showCredentials ? 'CUSTOM ROOM CREDENTIALS' : 'ROOM DETAILS LOCKED', style: TextStyle(color: showCredentials ? AppColors.cyan : AppColors.orange, fontWeight: FontWeight.w900, fontSize: 13))]),
                                const SizedBox(height: 10),
                                if (!isJoined) const Text('You have not joined this match yet. Join to view room details.', style: TextStyle(color: AppColors.orange, fontSize: 12))
                                else if (!isRoomVisible) const Text('Room ID & Password will be unlocked 5 minutes before match start time.', style: TextStyle(color: AppColors.orange, fontSize: 12))
                                else FutureBuilder<Map<String, dynamic>>(
                                  future: SecureBackend.instance.getMatchSecret(currentMatch.id),
                                  builder: (secretContext, secretSnap) {
                                    if (secretSnap.hasError) {
                                      final message = secretSnap.error.toString();
                                      final notReady = message.contains('permission-denied') || message.contains('failed-precondition');
                                      return Text(
                                        notReady ? 'Room details are not available yet. Please check again near match time.' : 'Unable to load room details. Please retry.',
                                        style: const TextStyle(color: AppColors.orange, fontSize: 12),
                                      );
                                    }
                                    if (!secretSnap.hasData) {
                                      return const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator(color: AppColors.cyan)));
                                    }
                                    final roomId = (secretSnap.data!['roomId'] ?? '').toString().trim();
                                    final roomPassword = (secretSnap.data!['roomPassword'] ?? '').toString().trim();
                                    if (roomId.isEmpty || roomPassword.isEmpty) {
                                      return const Text('Room ID & Password have not been published yet.', style: TextStyle(color: AppColors.orange, fontSize: 12));
                                    }
                                    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                      Expanded(child: Text('ID: $roomId', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.cyan))),
                                      Expanded(child: Text('Pass: $roomPassword', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.cyan))),
                                      IconButton(icon: const Icon(Icons.copy, color: AppColors.cyan), onPressed: () {
                                        Clipboard.setData(ClipboardData(text: 'Room ID: $roomId Password: $roomPassword'));
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied!')));
                                      }),
                                    ]);
                                  },
                                ),
                              ],
                            );
                          },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(width: double.infinity, height: 46, child: OutlinedButton.icon(style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.cyan), foregroundColor: AppColors.cyan, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), icon: const Icon(Icons.group, size: 20), label: const Text('VIEW ALL JOININGS / PARTICIPANTS', style: TextStyle(fontWeight: FontWeight.bold)), onPressed: () => _showAllJoinings(context, currentMatch))),
                      const SizedBox(height: 20),
                      const Text('ABOUT THIS MATCH & OFFICIAL RULES', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.2, color: AppColors.cyan)),
                      const SizedBox(height: 12),
                      _buildOfficialRulesCard(context, currentMatch),
                      const SizedBox(height: 24),
                      
                      StreamBuilder<DocumentSnapshot>(
                        stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
                        builder: (ctx, snapshot) {
                          bool isJoined = false;
                          if (snapshot.hasData && snapshot.data!.exists) {
                            final data = snapshot.data!.data() as Map<String, dynamic>;
                            final list = List<String>.from(data['joinedMatches'] ?? []);
                            isJoined = list.contains(currentMatch.id);
                          }
                          if (currentMatch.status == 'RESULTED' || currentMatch.status == 'CANCELLED') {
                            return Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.gold)), child: const Center(child: Text('MATCH COMPLETED / CANCELLED', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 14))));
                          }
                          if (isJoined) return Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: AppColors.green.withOpacity(0.15), borderRadius: BorderRadius.circular(10)), child: const Center(child: Text('ALREADY JOINED • READY FOR BATTLE', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.bold, fontSize: 14))));
                          
                          // 🔥 ENTRY LOCK BUTTON
                          return SizedBox(
                            width: double.infinity, height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: (slotsLeft <= 0 || isStarted) ? Colors.grey : AppColors.cyan, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                              onPressed: (slotsLeft <= 0 || isStarted) ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => SelectPositionScreen(match: currentMatch))),
                              child: Text(slotsLeft <= 0 ? 'JOINING FULL' : (isStarted ? 'ENTRY CLOSED' : 'JOIN TOURNAMENT (${currentMatch.entryFee} Coins)'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1)),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCol(String title, String val, Color c) { return Column(children: [Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)), const SizedBox(height: 4), Text(val, style: TextStyle(color: c, fontSize: 16, fontWeight: FontWeight.w900))]); }

}

void _showAllJoinings(BuildContext context, TournamentMatch match) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return Container(
        height: MediaQuery.of(ctx).size.height * 0.75,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ALL PARTICIPANTS',
                      style: GoogleFonts.orbitron(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.cyan,
                      ),
                    ),
                    Text(
                      '${match.title}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const Divider(color: AppColors.cardBorder),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('match_roster')
                    .where('matchId', isEqualTo: match.id)
                    .snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(child: PremiumLoadingView(compact: true));
                  }
                  if (snap.data!.docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'No players joined yet.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  }
                  
                  final entries = snap.data!.docs
                      .map((d) => d.data())
                      .toList()
                    ..sort((a, b) => ((a['slot'] ?? 0) as num).toInt().compareTo(((b['slot'] ?? 0) as num).toInt()));

                  return ListView.builder(
                    itemCount: entries.length,
                    itemBuilder: (ctx, i) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Slot ${entries[i]['slot']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entries[i]['ign'] ?? 'Unknown',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const Text(
                                      'Verified Player',
                                      style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.green.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'CONFIRMED',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

class SelectPositionScreen extends StatefulWidget {
  final TournamentMatch match;
  const SelectPositionScreen({super.key, required this.match});
  @override
  State<SelectPositionScreen> createState() => _SelectPositionScreenState();
}

class _SelectPositionScreenState extends State<SelectPositionScreen> {
  bool _acceptRules = false;
  bool _isJoining = false;

  Future<void> _scheduleMatchNotifications(TournamentMatch match) async {
    try {
      final matchTime = _parseMatchTime(match.matchTime);
      if (matchTime == null) return;
      final now = DateTime.now();
      if (matchTime.isBefore(now)) return;
      
      final tenMinBefore = matchTime.subtract(const Duration(minutes: 10));
      final fiveMinBefore = matchTime.subtract(const Duration(minutes: 5));

      if (tenMinBefore.isAfter(now)) {
        await flutterLocalNotificationsPlugin.zonedSchedule(
          match.id.hashCode + 1,
          '🔥 Match Starting Soon!',
          '${match.title} starts in 10 minutes. Get ready!',
          tz.TZDateTime.from(tenMinBefore, tz.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel',
              'High Importance Notifications',
              importance: Importance.max,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
      if (fiveMinBefore.isAfter(now)) {
        await flutterLocalNotificationsPlugin.zonedSchedule(
          match.id.hashCode + 2,
          '🔑 Room Details Available!',
          'Room ID: ${match.roomId} | Pass: ${match.roomPassword}\nJoin now!',
          tz.TZDateTime.from(fiveMinBefore, tz.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel',
              'High Importance Notifications',
              importance: Importance.max,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (e) {
      debugPrint("Notification Schedule Error: $e");
    }
  }

  Future<void> _joinPositionDialog(int slotNumber, String positionLabel) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      showCustomDialog(
        context: context,
        title: 'LOGIN REQUIRED',
        message: 'Please login or create a Battle Arena account to join matches.',
        icon: Icons.lock_clock,
        color: AppColors.cyan,
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final ignKey = 'battle_arena_last_ign_${user.uid}';
    final uidKey = 'battle_arena_last_game_uid_${user.uid}';
    final ignCtrl = TextEditingController(text: prefs.getString(ignKey) ?? '');
    final uidCtrl = TextEditingController(text: prefs.getString(uidKey) ?? '');
    _acceptRules = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LOCK POSITION',
                            style: GoogleFonts.orbitron(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.cyan,
                            ),
                          ),
                          Text(
                            positionLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.gold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const Divider(color: AppColors.cardBorder),
                  const SizedBox(height: 10),
                  Text(
                    'Tournament: ${widget.match.title}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ignCtrl,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'In-Game Nickname (Exact IGN)',
                      labelStyle: const TextStyle(color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.sports_esports, color: AppColors.cyan),
                      filled: true,
                      fillColor: AppColors.surfaceLight,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: uidCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Game UID (e.g. 192830491)',
                      labelStyle: const TextStyle(color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.fingerprint, color: AppColors.gold),
                      filled: true,
                      fillColor: AppColors.surfaceLight,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _acceptRules,
                          onChanged: (val) => setModalState(() => _acceptRules = val!),
                          activeColor: AppColors.green,
                        ),
                        const Expanded(
                          child: Text(
                            'I agree to record my screen and follow all Anti-Cheat & Fair Play rules.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Entry Fee to Deduct:',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        Text(
                          '${widget.match.entryFee} Coins',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.cyan,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isJoining ? null : () async {
                        final ign = ignCtrl.text.trim();
                        final uidVal = uidCtrl.text.trim();

                        if (!_acceptRules) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.red,
                              content: Text('You must accept the Anti-Cheat rules to join.'),
                            ),
                          );
                          return;
                        }
                        if (ign.isEmpty || uidVal.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter both IGN and Game UID')),
                          );
                          return;
                        }

                        setModalState(() => _isJoining = true);
                        try {
                          await SecureBackend.instance.joinMatch(
                            matchId: widget.match.id,
                            ign: ign,
                            gameUid: uidVal,
                            slot: slotNumber,
                            position: positionLabel,
                          );
                          // Remember the latest successfully used game identity for
                          // this signed-in account. Both fields remain editable next time.
                          await prefs.setString(ignKey, ign);
                          await prefs.setString(uidKey, uidVal);

                          await _scheduleMatchNotifications(widget.match);
                          if (!mounted) return;
                          // First close the join form, then automatically return one
                          // route to Match Details. Show the success popup on that screen,
                          // so the player cannot remain in the slot grid and re-enter.
                          final appNavigator = appNavigatorKey.currentState;
                          Navigator.pop(ctx); // close the slot confirmation sheet
                          appNavigator?.pop(); // close SelectPositionScreen only
                          final popupContext = appNavigatorKey.currentContext;
                          if (popupContext != null) {
                            showCustomDialog(
                              context: popupContext,
                              title: 'POSITION CONFIRMED! ⚔️',
                              message: 'Slot $positionLabel locked for $ign. Fee ${widget.match.entryFee} Coins deducted.',
                              icon: Icons.check_circle,
                              color: AppColors.green,
                            );
                          }
                        } catch (e) {
                          if (!mounted) return;
                          setModalState(() => _isJoining = false);
                          final errorText = e.toString().replaceAll('Exception: ', '');
                          if (errorText.startsWith('INSUFFICIENT_COINS:')) {
                            final parts = errorText.split(':');
                            Navigator.pop(ctx);
                            showCustomDialog(
                              context: context,
                              title: 'INSUFFICIENT COINS',
                              message: 'You need ${parts.length > 1 ? parts[1] : 'more'} more Coins. Current Balance: ${parts.length > 2 ? parts[2] : '0'} Coins',
                              icon: Icons.account_balance_wallet,
                              color: AppColors.red,
                              btnText: 'ADD COINS',
                              onBtnPressed: () {
                                Navigator.pop(context);
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                              },
                            );
                          } else {
                            showCustomDialog(
                              context: context,
                              title: 'JOIN FAILED',
                              message: errorText,
                              icon: Icons.error,
                              color: AppColors.red,
                            );
                          }
                        }
                      },
                      child: Text(
                        _isJoining ? 'PROCESSING...' : 'CONFIRM & LOCK POSITION',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    ignCtrl.dispose();
    uidCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    // Every tournament is displayed as individual numbered slots.

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SELECT MATCH POSITION',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1.1),
            ),
            Text(
              '${widget.match.title} • ${widget.match.entryFee} Coins Fee',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        backgroundColor: AppColors.surface,
        actions: [
          StreamBuilder<DocumentSnapshot>(
            stream: user == null
                ? null
                : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
            builder: (ctx, snap) {
              double total = 0.0;
              if (snap.hasData && snap.data!.exists) {
                final d = snap.data!.data() as Map<String, dynamic>;
                total = (((d['depositBalance'] ?? 0) as num) +
                        ((d['winningBalance'] ?? 0) as num) +
                        ((d['systemBalance'] ?? 0) as num))
                    .toDouble();
              }
              return Container(
                margin: const EdgeInsets.only(right: 14, top: 10, bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.gold.withOpacity(0.6)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.monetization_on, color: AppColors.gold, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '${total.toStringAsFixed(0)} C',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.gold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('match_roster').where('matchId', isEqualTo: widget.match.id).snapshots(),
        builder: (context, entriesSnapshot) {
          if (entriesSnapshot.hasError) {
            return const Center(child: Text('Unable to load match slots. Please retry.', style: TextStyle(color: AppColors.red)));
          }
          if (!entriesSnapshot.hasData) {
            return const Center(child: PremiumLoadingView(compact: true));
          }
          final slotsMap = <int, String>{};
          if (entriesSnapshot.hasData) {
            for (final entryDoc in _deduplicateMatchEntryDocs(entriesSnapshot.data!.docs)) {
              final entryData = entryDoc.data();
              final slot = (entryData['slot'] as num?)?.toInt();
              if (slot != null) slotsMap[slot] = (entryData['ign'] ?? 'Unknown').toString();
            }
          }
          return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cyan.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'AVAILABLE POSITIONS',
                    style: GoogleFonts.orbitron(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.cyan,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Filled: ${slotsMap.length}/${widget.match.totalSlots} Slots',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _buildLegendDot(AppColors.green, 'CONFIRMED'),
                      _buildLegendDot(AppColors.cyan, 'EMPTY'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_usesTwoGroupSlotLayout(widget.match) && widget.match.totalSlots == 4)
              Column(
                children: List.generate(4, (i) {
                  final slotNum = i + 1;
                  final groupName = slotNum <= 2 ? 'GROUP A' : 'GROUP B';
                  final groupSlot = ((slotNum - 1) % 2) + 1;
                  final isBooked = slotsMap.containsKey(slotNum);
                  final ign = slotsMap[slotNum];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (slotNum == 1 || slotNum == 3)
                        Padding(
                          padding: EdgeInsets.only(top: slotNum == 3 ? 18 : 0, bottom: 8),
                          child: Text(groupName, style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                        ),
                      _buildSlotRow(slotNum, '$groupName • SLOT $groupSlot', isBooked, ign, cardHeight: 52, bottomMargin: 8),
                    ],
                  );
                }),
              )
            else
              Column(
                children: List.generate(widget.match.totalSlots, (i) {
                  final slotNum = i + 1;
                  final isBooked = slotsMap.containsKey(slotNum);
                  final ign = slotsMap[slotNum];
                  return _buildSlotRow(slotNum, 'Slot #$slotNum', isBooked, ign);
                }),
              ),
            const SizedBox(height: 24),
          ],
        ),
      );
        },
      ),
    );
  }


  Widget _buildSlotRow(
    int slotNum,
    String label,
    bool isBooked,
    String? ign, {
    double? cardHeight,
    double bottomMargin = 8,
  }) {
    return Container(
      height: cardHeight,
      margin: EdgeInsets.only(bottom: bottomMargin),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isBooked ? AppColors.surfaceLight : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isBooked
              ? AppColors.green.withOpacity(0.5)
              : AppColors.cyan.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  isBooked ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: isBooked ? AppColors.green : AppColors.cyan,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (isBooked && ign != null)
                        Text(
                          'IGN: $ign',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isBooked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.green.withOpacity(0.18),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.green),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock, size: 12, color: AppColors.green),
                  SizedBox(width: 4),
                  Text(
                    'CONFIRMED',
                    style: TextStyle(
                      color: AppColors.green,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.cyan,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                minimumSize: const Size(58, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () => _joinPositionDialog(slotNum, label),
              child: const Text(
                'JOIN',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color c, String text) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
// ============================================================================
// PART 5 of 5: WALLET, ADMIN PANEL, PROFILE, HISTORY & STATIC PAGES
// ============================================================================

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedAmount = 25;
  final _customAmountCtrl = TextEditingController(text: '25');
  final _utrCtrl = TextEditingController();
  final _withdrawUpiCtrl = TextEditingController();
  final _withdrawAmountCtrl = TextEditingController();
  bool _isSubmitting = false;
  Uint8List? _screenshotBytes;
  String? _screenshotBase64;
  String? _screenshotName;
  final List<int> _presets = [11, 25, 50, 100, 200, 500, 1000];
  StreamSubscription<QuerySnapshot>? _paymentMethodsSub;
  List<QueryDocumentSnapshot> _activePaymentMethods = [];
  String _selectedPaymentMethodId = 'legacy_default';


  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _paymentMethodsSub = FirebaseFirestore.instance
        .collection('deposit_payment_methods')
        .where('active', isEqualTo: true)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      setState(() {
        _activePaymentMethods = snapshot.docs;
        if (_activePaymentMethods.isNotEmpty &&
            !_activePaymentMethods.any((doc) => doc.id == _selectedPaymentMethodId)) {
          final primary = _activePaymentMethods
              .where((doc) => (doc.data() as Map)['isPrimary'] == true)
              .toList();
          _selectedPaymentMethodId =
              primary.isNotEmpty ? primary.first.id : _activePaymentMethods.first.id;
        }
      });
    });
  }

  @override
  void dispose() {
    _paymentMethodsSub?.cancel();
    _tabController.dispose();
    _customAmountCtrl.dispose();
    _utrCtrl.dispose();
    _withdrawUpiCtrl.dispose();
    _withdrawAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 25,
        maxWidth: 720,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _screenshotBytes = bytes;
          _screenshotBase64 = base64Encode(bytes);
          _screenshotName = image.name;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.green,
              content: Text('✅ Gallery photo selected: ${image.name}'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.red,
            content: Text('Gallery open error: $e'),
          ),
        );
      }
    }
  }

  void _downloadQrCode(String upiPayload, int amount) {
    final qrUrl =
        'https://api.qrserver.com/v1/create-qr-code/?size=500x500&data=${Uri.encodeComponent(upiPayload)}';
    showCustomDialog(
      context: context,
      title: 'SAVE QR CODE',
      message:
          'Click below to view the QR Code. You can long-press the image to save it to your gallery.',
      icon: Icons.qr_code_2,
      color: AppColors.cyan,
      btnText: 'OPEN QR IMAGE',
      onBtnPressed: () {
        Navigator.pop(context);
        openExternalUrl(context, qrUrl);
      },
    );
  }

  Future<void> _submitDeposit() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final utr = _utrCtrl.text.trim();
    final amount = int.tryParse(_customAmountCtrl.text.trim());

    if (amount == null || amount < 11 || amount > 1000) {
      showCustomDialog(
        context: context,
        title: 'INVALID AMOUNT',
        message: 'Enter a valid deposit amount between 11 and 1,000 Coins.',
        icon: Icons.error_outline,
        color: AppColors.red,
      );
      return;
    }
    if (utr.length < 10) {
      showCustomDialog(
        context: context,
        title: 'INVALID UTR NUMBER',
        message: 'Please enter valid 12-digit UPI Ref / UTR Number.',
        icon: Icons.receipt_long,
        color: AppColors.orange,
      );
      return;
    }
    if (_screenshotBase64 == null) {
      showCustomDialog(
        context: context,
        title: 'PROOF REQUIRED',
        message: 'Please attach your payment screenshot.',
        icon: Icons.add_photo_alternate,
        color: AppColors.orange,
      );
      return;
    }

    final amountConfirmed = await _showExactAmountConfirmation(
      context,
      title: 'CONFIRM DEPOSIT AMOUNT',
      amount: amount.toString(),
      description: 'Type the exact amount you selected and paid. The request will not be submitted if it does not match.',
    );
    if (!amountConfirmed) return;

    setState(() => _isSubmitting = true);

    try {
      await SecureBackend.instance.submitDeposit(
        amount: amount,
        utr: utr,
        screenshotBase64: _screenshotBase64!,
        screenshotName: _screenshotName ?? 'Payment_Proof.jpg',
        paymentMethodId: _selectedPaymentMethodId,
      );

      _utrCtrl.clear();
      setState(() {
        _screenshotBytes = null;
        _screenshotBase64 = null;
        _screenshotName = null;
      });

      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'DEPOSIT DISPATCHED! 🚀',
          message:
              'Your deposit request of $amount Coins with UTR: $utr has been sent to Admin.',
          icon: Icons.verified,
          color: AppColors.green,
          btnText: 'OK',
        );
      }
    } catch (e) {
      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'SUBMISSION FAILED',
          message: 'Network issue: $e',
          icon: Icons.error,
          color: AppColors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitWithdrawal(double winningBalance) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final upi = _withdrawUpiCtrl.text.trim();
    final amount = int.tryParse(_withdrawAmountCtrl.text.trim()) ?? 0;

    if (amount < 11 || amount > 1000) {
      showCustomDialog(
        context: context,
        title: 'INVALID AMOUNT',
        message: 'Withdrawal amount must be between 11 and 1,000 Coins only.',
        icon: Icons.error_outline,
        color: AppColors.red,
      );
      return;
    }
    if (amount > winningBalance) {
      showCustomDialog(
        context: context,
        title: 'INSUFFICIENT WINNINGS',
        message:
            'You can only withdraw from your Winning Coins. Current: ${winningBalance.toStringAsFixed(0)} Coins',
        icon: Icons.account_balance_wallet,
        color: AppColors.orange,
      );
      return;
    }
    if (upi.isEmpty) {
      showCustomDialog(
        context: context,
        title: 'UPI REQUIRED',
        message: 'Please enter your registered UPI ID.',
        icon: Icons.phone_android,
        color: AppColors.orange,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await SecureBackend.instance.submitWithdrawal(amount: amount, upiId: upi);

      _withdrawAmountCtrl.clear();
      _withdrawUpiCtrl.clear();

      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'WITHDRAWAL INITIATED 💸',
          message: '$amount Coins payout request submitted to $upi.',
          icon: Icons.account_balance,
          color: AppColors.green,
        );
      }
    } catch (e) {
      if (mounted) {
        showCustomDialog(
          context: context,
          title: 'WITHDRAWAL ERROR',
          message: '$e',
          icon: Icons.error,
          color: AppColors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'MY WALLET',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
        ),
        backgroundColor: AppColors.surface,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long, color: AppColors.gold),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const WalletRequestHistoryScreen()),
            ),
            tooltip: 'Deposit / Withdrawal Requests',
          ),
          IconButton(
            icon: const Icon(Icons.history, color: AppColors.cyan),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PassbookScreen()),
            ),
            tooltip: 'Coin History',
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: user == null
            ? null
            : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          double deposit = 0.0;
          double winning = 0.0;
          double system = 0.0;
          double totalDeposited = 0.0;
          double totalWon = 0.0;
          double totalWithdrawn = 0.0;

          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            deposit = ((data['depositBalance'] ?? 0) as num).toDouble();
            winning = ((data['winningBalance'] ?? 0) as num).toDouble();
            system = ((data['systemBalance'] ?? 0) as num).toDouble();
            totalDeposited = ((data['totalDeposited'] ?? 0) as num).toDouble();
            totalWon = ((data['totalWonCoins'] ?? 0) as num).toDouble();
            totalWithdrawn = ((data['totalWithdrawn'] ?? 0) as num).toDouble();
          }
          final total = deposit + winning + system;

          return SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cyan.withOpacity(0.5)),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'TOTAL WALLET BALANCE',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${total.toStringAsFixed(2)} Coins',
                        style: GoogleFonts.orbitron(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                         color: AppColors.cyan,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(color: AppColors.cardBorder),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildSubBal('DEPOSIT', '${deposit.toStringAsFixed(0)}', AppColors.gold),
                          Container(width: 1, height: 30, color: AppColors.cardBorder),
                          _buildSubBal('WINNING', '${winning.toStringAsFixed(0)}', AppColors.green),
                          Container(width: 1, height: 30, color: AppColors.cardBorder),
                          _buildSubBal('SYSTEM', '${system.toStringAsFixed(0)}', AppColors.orange),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: AppColors.cyan,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    labelColor: Colors.black,
                    unselectedLabelColor: AppColors.textSecondary,
                    tabs: const [
                      Tab(text: 'ADD COINS'),
                      Tab(text: 'WITHDRAW'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedBuilder(
                  animation: _tabController,
                  builder: (context, _) {
                    if (_tabController.index == 0) {
                      final currentAmt = int.tryParse(_customAmountCtrl.text.trim()) ?? _selectedAmount;
                      
                      final selectedMethod = _activePaymentMethods
                          .where((doc) => doc.id == _selectedPaymentMethodId)
                          .toList();
                      final selectedUpiId = selectedMethod.isNotEmpty
                          ? ((selectedMethod.first.data() as Map)['upiId'] ?? AppConfig.upiId).toString()
                          : AppConfig.upiId;
                      final upiPayload = 'upi://pay?pa=$selectedUpiId&am=$currentAmt&cu=INR';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_activePaymentMethods.isNotEmpty) ...[
                            const Text('Select Payment Method:', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _activePaymentMethods.any((doc) => doc.id == _selectedPaymentMethodId)
                                  ? _selectedPaymentMethodId : _activePaymentMethods.first.id,
                              decoration: const InputDecoration(filled: true, labelText: 'Payment method'),
                              items: _activePaymentMethods.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                return DropdownMenuItem<String>(
                                  value: doc.id,
                                  child: Text('${data['name'] ?? 'UPI'} • ${data['upiId'] ?? ''}'),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value != null) setState(() => _selectedPaymentMethodId = value);
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Select Deposit Amount (Min 11 - Max 1000 Coins):',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _presets.map((amt) {
                              final isSel = _selectedAmount == amt;
                              return ChoiceChip(
                                label: Text('$amt'),
                                selected: isSel,
                                selectedColor: AppColors.cyan,
                                backgroundColor: AppColors.surfaceLight,
                                labelStyle: TextStyle(
                                  color: isSel ? Colors.black : AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                                onSelected: (_) {
                                  setState(() {
                                    _selectedAmount = amt;
                                    _customAmountCtrl.text = amt.toString();
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _customAmountCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Or Enter Custom Amount (11 - 1,000 Coins)',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              errorText: (currentAmt < 11 || currentAmt > 1000)
                                  ? 'Amount must be between 11 and 1,000'
                                  : null,
                            ),
                            onChanged: (v) {
                              final val = int.tryParse(v);
                              if (val != null) setState(() => _selectedAmount = val);
                            },
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Scan to Pay $currentAmt',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.gold,
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.surfaceLight,
                                        foregroundColor: AppColors.cyan,
                                        elevation: 0,
                                        side: const BorderSide(color: AppColors.cyan, width: 1),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: const Icon(Icons.download, size: 16),
                                      label: const Text(
                                        'Save QR',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                      onPressed: () => _downloadQrCode(upiPayload, currentAmt),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.3),
                                        blurRadius: 10,
                                        spreadRadius: 2,
                                      )
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      'https://api.qrserver.com/v1/create-qr-code/?size=220x220&data=${Uri.encodeComponent(upiPayload)}',
                                      width: 180,
                                      height: 180,
                                      fit: BoxFit.contain,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 180,
                                        height: 180,
                                        color: Colors.white,
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const Icon(Icons.qr_code_2, size: 80, color: Colors.black87),
                                            const SizedBox(height: 4),
                                            Text(
                                              'SCAN TO PAY $currentAmt',
                                              style: const TextStyle(
                                                color: Colors.black,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: AppColors.cyan),
                                    foregroundColor: AppColors.cyan,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text(
                                    'PAY DIRECT VIA UPI APP',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  onPressed: () => openExternalUrl(context, upiPayload),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _utrCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Enter 12-Digit UPI Ref / UTR No.',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _screenshotBytes != null ? AppColors.green : AppColors.cardBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          _screenshotBytes != null ? Icons.check_circle : Icons.add_photo_alternate,
                                          color: _screenshotBytes != null ? AppColors.green : AppColors.cyan,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _screenshotBytes != null ? 'Screenshot Attached' : 'Attach Payment Screenshot',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                                color: _screenshotBytes != null ? AppColors.green : AppColors.textPrimary,
                                              ),
                                            ),
                                            if (_screenshotName != null)
                                              Text(
                                                _screenshotName!,
                                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _screenshotBytes != null ? AppColors.surface : AppColors.cyan,
                                        foregroundColor: _screenshotBytes != null ? AppColors.cyan : Colors.black,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: Size.zero,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: Icon(_screenshotBytes != null ? Icons.change_circle : Icons.photo_library, size: 16),
                                      label: Text(
                                        _screenshotBytes != null ? 'Change' : 'Open Gallery',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                      onPressed: _pickScreenshot,
                                    ),
                                  ],
                                ),
                                if (_screenshotBytes != null) ...[
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      height: 140,
                                      width: double.infinity,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          Image.memory(_screenshotBytes!, fit: BoxFit.cover),
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: InkWell(
                                              onTap: () => setState(() {
                                                _screenshotBytes = null;
                                                _screenshotBase64 = null;
                                                _screenshotName = null;
                                              }),
                                              child: Container(
                                                padding: const EdgeInsets.all(4),
                                                decoration: const BoxDecoration(
                                                  color: Colors.black87,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(Icons.close, color: Colors.white, size: 16),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.cyan,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: _isSubmitting ? null : _submitDeposit,
                              child: _isSubmitting
                                  ? const SizedBox(width: 92, height: 5, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8))))
                                  : const Text(
                                      'SUBMIT PAYMENT FOR VERIFICATION',
                                      style: TextStyle(fontWeight: FontWeight.w900),
                                    ),
                            ),
                          ),
                        ],
                      );
                    } else {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Available to Withdraw:',
                                  style: TextStyle(color: AppColors.textSecondary),
                                ),
                                Text(
                                  '${winning.toStringAsFixed(2)} Coins',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _withdrawUpiCtrl,
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Enter UPI ID (e.g. yourname@upi)',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _withdrawAmountCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Withdrawal Amount (11 - 1000 Coins)',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              filled: true,
                              fillColor: AppColors.surfaceLight,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.green,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: _isSubmitting ? null : () => _submitWithdrawal(winning),
                              child: _isSubmitting
                                  ? const SizedBox(width: 92, height: 5, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8))))
                                  : const Text(
                                      'SUBMIT WITHDRAWAL REQUEST',
                                      style: TextStyle(fontWeight: FontWeight.w900),
                                    ),
                            ),
                          ),
                        ],
                      );
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWalletMetric(String label, double value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(value.toStringAsFixed(0), maxLines: 1,
            style: TextStyle(fontSize: 15, color: color, fontWeight: FontWeight.w900)),
          const Text('COINS', style: TextStyle(fontSize: 8, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _buildSubBal(String title, String val, Color c) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: c),
        ),
      ],
    );
  }
}

class WalletRequestHistoryScreen extends StatelessWidget {
  const WalletRequestHistoryScreen({super.key});

  Widget _requestList(String collection, bool isDeposit, String emptyText) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text('Please sign in.'));
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection(collection)
          .where('userId', isEqualTo: user.uid)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load request history.', style: TextStyle(color: AppColors.textSecondary)));
        }
        if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
        if (snapshot.data!.docs.isEmpty) return Center(child: Text(emptyText, style: const TextStyle(color: AppColors.textSecondary)));
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            final doc = snapshot.data!.docs[index];
            final data = doc.data();
            final status = (data['status'] ?? 'PENDING').toString().toUpperCase();
            final amount = (data['amount'] as num?)?.toStringAsFixed(0) ?? '0';
            final rejected = status == 'REJECTED';
            final complete = status == 'APPROVED' || status == 'COMPLETED';
            final statusColor = rejected ? AppColors.red : (complete ? AppColors.green : AppColors.orange);
            final dateValue = data['createdAt'] ?? data['timestamp'];
            final dateText = dateValue is Timestamp ? dateValue.toDate().toString().substring(0, 16) : 'Date not available';
            final reference = isDeposit
                ? (data['utr'] ?? '').toString()
                : (data['transactionReference'] ?? data['upiId'] ?? '').toString();
            final reason = (data['reviewReason'] ?? data['rejectReason'] ?? '').toString().trim();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(isDeposit ? 'DEPOSIT REQUEST' : 'WITHDRAWAL REQUEST',
                      style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w900))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                      child: Text(status, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.w900)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text('$amount Coins', style: const TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('Request ID: ${doc.id}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  Text('Date: $dateText', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                  if (reference.isNotEmpty) Text(isDeposit ? 'UTR: $reference' : 'UPI: $reference',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  if (reason.isNotEmpty) Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Admin Note: $reason', style: const TextStyle(color: AppColors.orange, fontSize: 11)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('WALLET REQUEST HISTORY', style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: AppColors.surface,
          bottom: const TabBar(
            indicatorColor: AppColors.cyan,
            labelColor: AppColors.cyan,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [Tab(text: 'DEPOSITS'), Tab(text: 'WITHDRAWALS')],
          ),
        ),
        body: TabBarView(children: [
          _requestList('deposit_requests', true, 'No deposit requests yet.'),
          _requestList('withdrawals', false, 'No withdrawal requests yet.'),
        ]),
      ),
    );
  }
}

class PassbookScreen extends StatelessWidget {
  const PassbookScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('COIN HISTORY'),
        backgroundColor: AppColors.surface,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('passbook')
            .where('userId', isEqualTo: user?.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: PremiumLoadingView(compact: true));
          }
          
          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) => (b['createdAt'] as Timestamp).compareTo(a['createdAt'] as Timestamp));
            
          if (docs.isEmpty) {
            return const Center(
              child: Text('No transactions yet.', style: TextStyle(color: AppColors.textSecondary)),
            );
          }
          
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (ctx, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final type = d['type'] ?? '';
              final amount = (d['amount'] as num?)?.toDouble() ?? 0.0;
              final isDebit = type == 'MATCH_ENTRY' || type == 'WITHDRAWAL_REQUEST' || type == 'ADMIN_DEBIT';
              final reason = d['reason'] != null ? '\nReason: ${d['reason']}' : '';
              
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d['title'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            '$type$reason',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${isDebit ? '-' : '+'}${amount.toStringAsFixed(0)} Coins',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDebit ? AppColors.red : AppColors.green,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class AdminAnalyticsCard extends StatelessWidget {
  const AdminAnalyticsCard({super.key});

  Future<List<int>> _loadCounts() async {
    await SecureBackend.instance.adminBackfillPrizeAnalytics();
    final matches = FirebaseFirestore.instance.collection('matches');
    final results = await Future.wait([
      matches.count().get(),
      matches.where('status', isEqualTo: 'UPCOMING').count().get(),
      matches.where('status', isEqualTo: 'ONGOING').count().get(),
      matches.where('status', isEqualTo: 'RESULTED').count().get(),
      matches.where('status', isEqualTo: 'CANCELLED').count().get(),
    ]);
    final players = await FirebaseFirestore.instance.collection('users').count().get();
    final analytics = await FirebaseFirestore.instance.collection('settings').doc('battle_arena_analytics').get();
    final prize = ((analytics.data()?['legacyPrizeDistributed'] as num?)?.toInt() ?? 0) +
        ((analytics.data()?['totalPrizeDistributed'] as num?)?.toInt() ?? 0);
    return [...results.map((item) => item.count ?? 0), players.count ?? 0, prize];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>>(
      future: _loadCounts(),
      builder: (context, snapshot) {
        final counts = snapshot.data ?? const [0, 0, 0, 0, 0, 0, 0];
        const labels = ['TOTAL MATCHES', 'UPCOMING', 'LIVE', 'RESULTED', 'CANCELLED', 'PLAYERS', 'PRIZE DISTRIBUTED'];
        const colors = [AppColors.cyan, AppColors.gold, AppColors.green, AppColors.cyan, AppColors.red, AppColors.cyan, AppColors.gold];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TOURNAMENT ANALYTICS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 14)),
              const SizedBox(height: 12),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator(minHeight: 2),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(labels.length, (i) => Container(
                  width: 104,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    children: [
                      Text(snapshot.hasError ? '—' : '${counts[i]}',
                        style: TextStyle(color: colors[i], fontSize: 20, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text(labels[i], textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 8, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AdminResultsList extends StatefulWidget {
  const AdminResultsList({super.key});

  @override
  State<AdminResultsList> createState() => _AdminResultsListState();
}

class _AdminResultsListState extends State<AdminResultsList> {
  static const int _pageSize = 10;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> _docs = [];
  final TextEditingController _searchCtrl = TextEditingController();
  QueryDocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  String _searchQuery = '';
  String _modeFilter = 'ALL';
  String _dateFilter = 'ALL';
  bool _loading = false;
  bool _hasMore = true;
  bool _allResultsLoaded = false;
  bool _loadingAllResults = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    SecureBackend.instance.adminBackfillMatchSchedules().catchError((error) {
      debugPrint('Legacy match schedule migration failed: $error');
    }).whenComplete(_loadNextPage);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesFilters(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final title = (data['title'] ?? '').toString().toLowerCase();
    final id = doc.id.toLowerCase();
    if (_searchQuery.isNotEmpty && !title.contains(_searchQuery) && !id.contains(_searchQuery)) return false;
    if (_modeFilter != 'ALL') {
      final selectedMode = kGameModes.firstWhere(
        (item) => item.title.toUpperCase() == _modeFilter,
        orElse: () => kGameModes.first,
      );
      final match = TournamentMatch(
        id: doc.id,
        title: (data['title'] ?? '').toString(),
        mode: (data['mode'] ?? '').toString(),
        map: (data['map'] ?? '').toString(),
        version: (data['version'] ?? 'FF MAX').toString(),
        banner: (data['banner'] ?? '').toString(),
        prizePool: (data['prizePool'] as num?)?.toInt() ?? 0,
        perKill: (data['perKill'] as num?)?.toInt() ?? 0,
        entryFee: (data['entryFee'] as num?)?.toInt() ?? 0,
        totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 0,
        filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0,
        matchTime: (data['matchTime'] ?? '').toString(),
        status: (data['status'] ?? '').toString(),
        roomId: '',
        roomPassword: '',
      );
      if (!_matchBelongsToGameMode(match, selectedMode)) return false;
    }
    if (_dateFilter != 'ALL') {
      final schedule = data['scheduledAt'];
      if (schedule is! Timestamp) return false;
      final days = int.tryParse(_dateFilter) ?? 0;
      final scheduledAt = schedule.toDate();
      final now = DateTime.now();
      if (scheduledAt.isAfter(now) || scheduledAt.isBefore(now.subtract(Duration(days: days)))) return false;
    }
    return true;
  }

  Future<void> _loadNextPage() async {
    if (_loading || !_hasMore) return;
    setState(() { _loading = true; _error = null; });
    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance
          .collection('matches')
          .where('status', whereIn: ['RESULTED', 'CANCELLED'])
          .orderBy('scheduledAt', descending: true)
          .limit(_pageSize);
      if (_lastDocument != null) query = query.startAfterDocument(_lastDocument!);
      final page = await query.get();
      if (!mounted) return;
      setState(() {
        _docs.addAll(page.docs);
        if (page.docs.isNotEmpty) _lastDocument = page.docs.last;
        _hasMore = page.docs.length == _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e; _loading = false; });
    }
  }

  Future<void> _loadAllForFilters() async {
    if (_allResultsLoaded || _loadingAllResults) return;
    _loadingAllResults = true;
    try {
      // Wait for the initial 10-item page to finish before replacing it with
      // the complete admin result set used by global search and filters.
      while (_loading && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      if (!mounted || _allResultsLoaded) return;
      setState(() { _loading = true; _error = null; });
      final snapshot = await FirebaseFirestore.instance
          .collection('matches')
          .where('status', whereIn: ['RESULTED', 'CANCELLED'])
          .orderBy('scheduledAt', descending: true)
          .get();
      if (!mounted) return;
      setState(() {
        _docs
          ..clear()
          ..addAll(snapshot.docs);
        _lastDocument = snapshot.docs.isEmpty ? null : snapshot.docs.last;
        _hasMore = false;
        _allResultsLoaded = true;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = e; _loading = false; });
    } finally {
      _loadingAllResults = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_docs.isEmpty && _loading) {
      return const Center(child: PremiumLoadingView(compact: true));
    }
    if (_docs.isEmpty && _error != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text('Results could not be loaded: $_error', style: const TextStyle(color: AppColors.textSecondary)),
      ));
    }
    if (_docs.isEmpty) {
      return const Center(child: Text('No published results yet.', style: TextStyle(color: AppColors.textSecondary)));
    }

    final visibleDocs = _docs.where(_matchesFilters).toList();
    final modes = ['ALL', ...kGameModes.map((mode) => mode.title.toUpperCase())];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search Match ID or Title (press enter for all results)',
              prefixIcon: const Icon(Icons.search, color: AppColors.cyan),
              suffixIcon: _searchQuery.isEmpty ? null : IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() { _searchCtrl.clear(); _searchQuery = ''; }),
              ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
            onSubmitted: (_) => _loadAllForFilters(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(child: DropdownButtonFormField<String>(
                initialValue: _modeFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Mode', filled: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                items: modes.map((mode) => DropdownMenuItem(value: mode, child: Text(mode == 'ALL' ? 'ALL MODES' : mode, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (value) { setState(() => _modeFilter = value ?? 'ALL'); _loadAllForFilters(); },
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                initialValue: _dateFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Date', filled: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('ALL TIME')),
                  DropdownMenuItem(value: '7', child: Text('LAST 7 DAYS')),
                  DropdownMenuItem(value: '30', child: Text('LAST 30 DAYS')),
                  DropdownMenuItem(value: '90', child: Text('LAST 90 DAYS')),
                ],
                onChanged: (value) { setState(() => _dateFilter = value ?? 'ALL'); _loadAllForFilters(); },
              )),
            ],
          ),
        ),
        Expanded(child: visibleDocs.isEmpty
          ? Center(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_docs.isEmpty ? 'No published results yet.' : 'No results match these filters.',
                  style: const TextStyle(color: AppColors.textSecondary)),
                if (_hasMore) TextButton(onPressed: _loadNextPage, child: const Text('LOAD NEXT 10 RESULTS')),
              ],
            ))
          : ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: visibleDocs.length + (_hasMore || _loading || _error != null ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == visibleDocs.length) {
          if (_error != null) {
            return TextButton(onPressed: _loadNextPage, child: const Text('RETRY LOADING RESULTS'));
          }
          if (_loading) {
            return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
          }
          return Center(child: TextButton.icon(
            onPressed: _loadNextPage,
            icon: const Icon(Icons.expand_more),
            label: const Text('LOAD NEXT 10 RESULTS'),
          ));
        }

        final doc = visibleDocs[i];
        final data = doc.data();
        final modeData = kGameModes.firstWhere((m) => m.title.toUpperCase() == (data['mode'] ?? '').toString().toUpperCase(), orElse: () => kGameModes.first);
        final match = TournamentMatch(
          id: doc.id,
          title: data['title'] ?? '',
          mode: data['mode'] ?? '',
          map: data['map'] ?? '',
          version: 'FF MAX',
          banner: data['banner'] ?? modeData.banner,
          prizePool: (data['prizePool'] as num?)?.toInt() ?? 0,
          perKill: (data['perKill'] as num?)?.toInt() ?? 0,
          entryFee: (data['entryFee'] as num?)?.toInt() ?? 0,
          totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 48,
          filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0,
          matchTime: data['matchTime'] ?? '',
          scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : null,
          status: data['status'] ?? 'UPCOMING',
          roomId: data['roomId'] ?? 'TBD',
          roomPassword: data['roomPassword'] ?? 'TBD',
          rejectReason: data['cancelReason'],
          resultTime: data['resultTime'],
          resultNote: data['resultNote'],
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold.withOpacity(0.5)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${match.title} • ${match.id}', style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w900, fontSize: 13)),
                  Text(match.status == 'CANCELLED'
                      ? 'CANCELLED • ${match.rejectReason ?? 'No reason saved'}'
                      : 'Match time: ${match.matchTime}',
                    style: const TextStyle(fontSize: 11, color: AppColors.gold)),
                  Text('Prize Pool: ${match.prizePool} Coins', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              )),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                icon: const Icon(Icons.visibility, size: 16),
                label: const Text('VIEW RESULT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MatchResultDetailScreen(match: match))),
              ),
            ],
          ),
        );
      },
    )),
      ],
    );
  }
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = "";
  String _depositSearch = '';
  String _withdrawSearch = '';
  String _selectedMatchStatus = 'ALL';
  String? _selectedCreateMode;
  final _createTimeCtrl = TextEditingController();
  final _createTitleCtrl = TextEditingController();
  final _createMapCtrl = TextEditingController();
  final _createEntryCtrl = TextEditingController();
  final _createPrizeCtrl = TextEditingController();
  final _createPerKillCtrl = TextEditingController();
  final _createSlotsCtrl = TextEditingController();
  final _maintenanceTimeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 11, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _createTimeCtrl.dispose();
    _createTitleCtrl.dispose();
    _createMapCtrl.dispose();
    _createEntryCtrl.dispose();
    _createPrizeCtrl.dispose();
    _createPerKillCtrl.dispose();
    _createSlotsCtrl.dispose();
    _maintenanceTimeCtrl.dispose();
    super.dispose();
  }

  void _logAdminAction(String action) {
    FirebaseFirestore.instance.collection('admin_logs').add({
      'action': action,
      'adminEmail': FirebaseAuth.instance.currentUser?.email,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _sendNotify(String title, String desc) async {
    await SecureBackend.instance.adminPublishAnnouncement(title: title, body: desc);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement saved and push delivery queued.')),
      );
    }
  }

  Future<void> _showNotifyAllUsersDialog() async {
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('NOTIFY ALL USERS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                maxLength: 70,
                decoration: const InputDecoration(labelText: 'Notification Title', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: messageController,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Notification Message', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('CANCEL')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
            onPressed: () {
              if (titleController.text.trim().isEmpty || messageController.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('SEND TO ALL'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await _sendNotify(titleController.text.trim(), messageController.text.trim());
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Notification error: $e')));
      }
    }
    titleController.dispose();
    messageController.dispose();
  }

  Future<void> _showNotifySpecificUsersDialog() async {
    final idsController = TextEditingController();
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('NOTIFY SPECIFIC USERS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: idsController, minLines: 2, maxLines: 4,
            decoration: const InputDecoration(labelText: 'User UIDs (comma or new line separated)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: titleController, maxLength: 70,
            decoration: const InputDecoration(labelText: 'Notification Title', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: messageController, maxLines: 4, maxLength: 500,
            decoration: const InputDecoration(labelText: 'Notification Message', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('CANCEL')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
            onPressed: () {
              final ids = idsController.text.split(RegExp(r'[\s,]+')).where((id) => id.trim().isNotEmpty).toSet();
              if (ids.isEmpty || ids.length > 200 || titleController.text.trim().isEmpty || messageController.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('SEND TO SELECTED'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        final ids = idsController.text.split(RegExp(r'[\s,]+')).map((id) => id.trim()).where((id) => id.isNotEmpty).toSet().toList();
        final queued = await SecureBackend.instance.adminNotifyUsers(
          userIds: ids, title: titleController.text.trim(), body: messageController.text.trim());
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.green,
          content: Text('Notification queued for ${queued['recipientCount'] ?? 0} selected users.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Notification error: $e')));
      }
    }
    idsController.dispose(); titleController.dispose(); messageController.dispose();
  }

  Future<void> _sendSpecificMatchNotification({
    required String matchId,
    required String title,
    required String message,
  }) async {
    final result = await SecureBackend.instance.adminNotifyMatchPlayers(
      matchId: matchId,
      title: title,
      body: message,
    );
    final recipientCount = (result['recipientCount'] as num?)?.toInt() ?? 0;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppColors.green, content: Text('Notification queued for $recipientCount joined players.')),
      );
    }
  }

  Future<void> _showNotifySpecificMatchPlayersDialog() async {
    final titleController = TextEditingController(text: 'MATCH ROOM DETAILS');
    final messageController = TextEditingController(text: 'Your match room is ready. Join the room before the match starts.');
    String? selectedMatchId;

    final selectedMatch = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('NOTIFY SPECIFIC MATCH PLAYERS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('matches').snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(12), child: PremiumLoadingView(compact: true));
                      final matches = snapshot.data!.docs.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return data['isDeleted'] != true && data['status'] != 'CANCELLED';
                      }).toList();
                      if (matches.isEmpty) return const Text('No matches available.');
                      final value = matches.any((doc) => doc.id == selectedMatchId) ? selectedMatchId : null;
                      return DropdownButtonFormField<String>(
                        value: value,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Select Match', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder()),
                        items: matches.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return DropdownMenuItem<String>(value: doc.id, child: Text('${doc.id} • ${data['title'] ?? 'Match'}', overflow: TextOverflow.ellipsis));
                        }).toList(),
                        onChanged: (value) => setDialogState(() => selectedMatchId = value),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: titleController, maxLength: 70, decoration: const InputDecoration(labelText: 'Notification Title', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: messageController, maxLines: 4, maxLength: 500, decoration: const InputDecoration(labelText: 'Message (Room ID & Pass will be appended)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  const Text('Only players listed in this match’s match_entries will receive the alert.', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CANCEL')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
              onPressed: selectedMatchId == null || titleController.text.trim().isEmpty || messageController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, selectedMatchId),
              child: const Text('SEND TO MATCH PLAYERS'),
            ),
          ],
        ),
      ),
    );
    if (selectedMatch != null && selectedMatch.isNotEmpty) {
      try {
        await _sendSpecificMatchNotification(
          matchId: selectedMatch,
          title: titleController.text.trim(),
          message: messageController.text.trim(),
        );
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Match alert error: $e')));
      }
    }
    titleController.dispose();
    messageController.dispose();
  }

  void _showAdjustCoinsDialog(DocumentSnapshot doc) {
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    String selectedBal = 'winningBalance';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('ADJUST COINS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: selectedBal,
              decoration: InputDecoration(
                labelText: 'Select Balance Type',
                filled: true,
                fillColor: AppColors.surfaceLight,
                border: const OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'depositBalance', child: Text('Deposit Coins')),
                DropdownMenuItem(value: 'winningBalance', child: Text('Winning Coins')),
                DropdownMenuItem(value: 'systemBalance', child: Text('System Coins')),
              ],
              onChanged: (v) => selectedBal = v!,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (e.g. 50 or -50)',
                filled: true,
                fillColor: AppColors.surfaceLight,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason (e.g. Bonus, Penalty)',
                filled: true,
                fillColor: AppColors.surfaceLight,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
            onPressed: () async {
              final amt = int.tryParse(amountCtrl.text) ?? 0;
              final reason = reasonCtrl.text.trim();
              if (amt != 0 && reason.isNotEmpty) {
                showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                    backgroundColor: AppColors.surface,
                    title: const Text('Are you sure?'),
                    content: Text('Do you want to ${amt > 0 ? "ADD" : "DEDUCT"} $amt Coins to this user?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: const Text('NO')),
                      ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(c);
                          await SecureBackend.instance.adminAdjustWallet(
                            userId: doc.id,
                            bucket: selectedBal,
                            delta: amt.toDouble(),
                            reason: reason,
                          );
                          if (context.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(backgroundColor: AppColors.green, content: Text('Coins Adjusted!')),
                            );
                          }
                        },
                        child: const Text('YES'),
                      ),
                    ],
                  ),
                );
              }
            },
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );
  }

  Future<void> _editMatchDialog(BuildContext context, TournamentMatch match) async {
    final titleCtrl = TextEditingController(text: match.title);
    final mapCtrl = TextEditingController(text: match.map);
    final entryCtrl = TextEditingController(text: match.entryFee.toString());
    final prizeCtrl = TextEditingController(text: match.prizePool.toString());
    final perKillCtrl = TextEditingController(text: match.perKill.toString());
    final slotsCtrl = TextEditingController(text: match.totalSlots.toString());
    final timeCtrl = TextEditingController(text: match.matchTime);
    final roomCtrl = TextEditingController(text: match.roomId);
    final passCtrl = TextEditingController(text: match.roomPassword);
    try {
      final secret = await SecureBackend.instance.adminGetMatchSecret(match.id);
      roomCtrl.text = (secret['roomId'] ?? '').toString();
      passCtrl.text = (secret['roomPassword'] ?? '').toString();
    } catch (e) {
      debugPrint('Admin room-secret preload failed: $e');
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('EDIT MATCH: ${match.id}', style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.cyan)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
                TextField(controller: titleCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Match Title', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)))),
                const SizedBox(height: 10),
                TextField(controller: mapCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Map', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: entryCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Entry Fee (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: prizeCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Prize Pool (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextField(controller: perKillCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Per Kill (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: slotsCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Total Slots', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(controller: timeCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Match Time', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextField(controller: roomCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Room ID', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: passCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(labelText: 'Room Password', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))))),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
                    onPressed: () async {
                      final newTitle = titleCtrl.text.trim().isEmpty ? match.title : titleCtrl.text.trim();
                      final newMap = mapCtrl.text.trim().isEmpty ? match.map : mapCtrl.text.trim();
                      final newEntry = int.tryParse(entryCtrl.text.trim()) ?? match.entryFee;
                      final newPrize = int.tryParse(prizeCtrl.text.trim()) ?? match.prizePool;
                      final newKill = int.tryParse(perKillCtrl.text.trim()) ?? match.perKill;
                      final newSlots = int.tryParse(slotsCtrl.text.trim());
                      if (newSlots == null || newSlots < 1 || newSlots > 100) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Total slots must be between 1 and 100.')));
                        return;
                      }
                      final newTime = timeCtrl.text.trim().isEmpty ? match.matchTime : timeCtrl.text.trim();
                      final newRoom = roomCtrl.text.trim();
                      final newPass = passCtrl.text.trim();
                      final parsedSchedule = _parseMatchTime(newTime);
                      if (parsedSchedule == null ||
                          (match.status.toUpperCase() == 'UPCOMING' &&
                              !parsedSchedule.isAfter(DateTime.now()))) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid future match time.')),
                        );
                        return;
                      }

                      try {
                        if (newRoom.isEmpty != newPass.isEmpty) {
                          throw Exception('Enter both Room ID and Room Password, or leave both empty.');
                        }
                        if (newRoom.isNotEmpty && newPass.isNotEmpty) {
                          await SecureBackend.instance.adminSaveMatchSecrets(
                            matchId: match.id,
                            roomId: newRoom,
                            roomPassword: newPass,
                          );
                        }

                        await SecureBackend.instance.adminUpdateMatch(
                          matchId: match.id, title: newTitle, map: newMap,
                          entryFee: newEntry, prizePool: newPrize, perKill: newKill,
                          totalSlots: newSlots, matchTime: newTime, scheduledAt: parsedSchedule,
                          clearRoomSecrets: newRoom.isEmpty,
                        );

                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(backgroundColor: AppColors.green, content: Text('✅ ${match.id} updated live!')),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      }
                    },
                    child: const Text('SAVE LIVE CHANGES', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

    void _viewScreenshotDialog(BuildContext context, String? base64String, String utr, String amount, String userName, [String screenshotName = 'Payment_Proof.jpg']) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('PAYMENT SCREENSHOT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.gold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const Divider(color: AppColors.cardBorder),
              const SizedBox(height: 8),
              if (base64String != null && base64String.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: InteractiveViewer(
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 350),
                      child: Image.memory(base64Decode(base64String), fit: BoxFit.contain),
                    ),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No screenshot uploaded by user', style: TextStyle(color: AppColors.textSecondary)),
                ),
              const SizedBox(height: 12),
              Text('UTR: $utr • $amount Coins', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.cyan, fontSize: 14)),
              Text('Sender: $userName', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              
              // 🔥 NAYA BUTTON: Screenshot Download Karne Ke Liye
              if (base64String != null && base64String.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold, 
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.download),
                    label: const Text('DOWNLOAD SCREENSHOT', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () async {
                      try {
                        final imageBytes = base64Decode(base64String);
                        var extension = 'jpg';
                        var mimeType = 'image/jpeg';
                        if (imageBytes.length >= 8 &&
                            imageBytes[0] == 0x89 && imageBytes[1] == 0x50 &&
                            imageBytes[2] == 0x4E && imageBytes[3] == 0x47) {
                          extension = 'png';
                          mimeType = 'image/png';
                        } else if (imageBytes.length >= 12 &&
                            String.fromCharCodes(imageBytes.sublist(0, 4)) == 'RIFF' &&
                            String.fromCharCodes(imageBytes.sublist(8, 12)) == 'WEBP') {
                          extension = 'webp';
                          mimeType = 'image/webp';
                        } else if (imageBytes.length >= 12 &&
                            String.fromCharCodes(imageBytes.sublist(4, 8)) == 'ftyp') {
                          final brand = String.fromCharCodes(imageBytes.sublist(8, 12));
                          if (brand == 'avif' || brand == 'avis') {
                            extension = 'avif';
                            mimeType = 'image/avif';
                          } else {
                            extension = brand == 'mif1' ? 'heif' : 'heic';
                            mimeType = brand == 'mif1' ? 'image/heif' : 'image/heic';
                          }
                        }
                        final safeUtr = utr.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
                        final savedUri = await const MethodChannel('battle_arena/gallery').invokeMethod<String>(
                          'saveImageToGallery',
                          {
                            'bytes': imageBytes,
                            'fileName': 'BattleArena_Deposit_${safeUtr}_${DateTime.now().millisecondsSinceEpoch}.${extension}',
                            'mimeType': mimeType,
                          },
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            backgroundColor: AppColors.green,
                            content: Text(savedUri == null ? 'Screenshot saved to Gallery.' : 'Screenshot saved to Gallery.'),
                          ));
                        }
                      } catch (error) {
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(backgroundColor: AppColors.red, content: Text('Could not save screenshot: $error')),
                        );
                      }
                    },
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('CLOSE PREVIEW'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _promptAdminPassword(String type, VoidCallback onSuccess) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdTokenResult(true);
      if (token.claims?['admin'] == true) {
        onSuccess();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.red,
          content: Text('Admin permission is required for this action.'),
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: AppColors.red,
        content: Text('Admin verification failed: $e'),
      ));
    }
  }

  void _showRejectReasonDialog(String type, DocumentSnapshot doc) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('REJECT $type', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            labelText: 'Reason for Rejection',
            filled: true,
            fillColor: AppColors.surfaceLight,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red, foregroundColor: Colors.white),
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a reason.')));
                return;
              }
              Navigator.pop(ctx);
              try {
                if (type == 'Deposit') {
                  await SecureBackend.instance.adminReviewDeposit(
                    requestId: doc.id, approve: false, reason: reason,
                  );
                } else {
                  await SecureBackend.instance.adminReviewWithdrawal(
                    requestId: doc.id, approve: false, reason: reason,
                  );
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.green, content: Text('Request Rejected Successfully')));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            },
            child: const Text('REJECT'),
          ),
        ],
      ),
    );
  }

  Future<void> _approveDeposit(BuildContext context, DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>;
    if (data['status'] == 'APPROVED') {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.red, content: Text('This deposit is already approved!')));
      }
      return;
    }
        final amount = (data['amount'] as num).toDouble();
        final exactAmountText = amount == amount.truncateToDouble()
        ? amount.toInt().toString()
        : amount.toString();
    final amountConfirmed = await _showExactAmountConfirmation(
      context,
      title: 'VERIFY BANK DEPOSIT',
      amount: exactAmountText,
      description: 'Check the bank/UPI statement first, then type the exact received amount to approve this deposit.',
    );
    if (!amountConfirmed) return;

    try {
      await SecureBackend.instance.adminReviewDeposit(
        requestId: doc.id,
        approve: true,
        reason: 'Verified by admin',
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.green, content: Text('✅ Deposit of $amount Coins approved!')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Error approving: ${e.toString().replaceAll('Exception: ', '')}')));
      }
    }
  }

  void _approveWithdrawal(BuildContext context, DocumentSnapshot doc) async {
    final referenceCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('CONFIRM WITHDRAWAL PAYMENT', style: TextStyle(color: AppColors.gold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter the bank / UPI transaction reference after sending the payout.'),
            const SizedBox(height: 12),
            TextField(
              controller: referenceCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Payout UTR / Transaction ID',
                hintText: 'Enter payment reference',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () {
              if (referenceCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Payout reference is required.')),
                );
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: const Text('MARK AS PAID'),
          ),
        ],
      ),
    );
    final reference = referenceCtrl.text.trim();
    referenceCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    try {
      await SecureBackend.instance.adminReviewWithdrawal(
        requestId: doc.id,
        approve: true,
        reason: 'Payout marked as paid by admin',
        transactionReference: reference,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.green,
          content: Text('Withdrawal marked as paid.'),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.red,
          content: Text('Withdrawal review failed: $e'),
        ));
      }
    }
  }


  void _showReplyDialog(BuildContext context, DocumentSnapshot doc) {
    final remarkCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reply to Ticket', style: TextStyle(color: AppColors.cyan)),
        content: TextField(
          controller: remarkCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Admin Remark / Resolution',
            filled: true,
            fillColor: AppColors.surfaceLight,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final remark = remarkCtrl.text.trim();
              if (remark.isEmpty) return;
              try {
                await doc.reference.update({
                  'status': 'Resolved',
                  'adminRemark': remark,
                  'resolvedAt': FieldValue.serverTimestamp(),
                });
                if (context.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(backgroundColor: AppColors.red, content: Text('Reply failed: $e')),
                  );
                }
              } finally {
                remarkCtrl.dispose();
              }
            },
            child: const Text('Submit Reply'),
          ),
        ],
      ),
    );
  }

  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('ADMIN PANEL', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        backgroundColor: AppColors.surface,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.gold,
          labelColor: AppColors.gold,
          unselectedLabelColor: AppColors.textSecondary,
          isScrollable: true,
          tabs: [
            const Tab(icon: Icon(Icons.sports_esports), text: 'MATCHES'),
            const Tab(icon: Icon(Icons.notifications_active), text: 'ALERTS'),
            Tab(icon: StreamBuilder<QuerySnapshot>(stream: FirebaseFirestore.instance.collection('deposit_requests').where('status', isEqualTo: 'PENDING').snapshots(), builder: (ctx, snap) { int c = snap.data?.docs.length ?? 0; return Badge(isLabelVisible: c > 0, label: Text('$c'), backgroundColor: AppColors.red, child: const Icon(Icons.arrow_downward)); }), text: 'DEPOSITS'),
            Tab(icon: StreamBuilder<QuerySnapshot>(stream: FirebaseFirestore.instance.collection('withdrawals').where('status', isEqualTo: 'PENDING').snapshots(), builder: (ctx, snap) { int c = snap.data?.docs.length ?? 0; return Badge(isLabelVisible: c > 0, label: Text('$c'), backgroundColor: AppColors.red, child: const Icon(Icons.arrow_upward)); }), text: 'WITHDRAWALS'),
            const Tab(icon: Icon(Icons.emoji_events), text: 'RESULTS'),
            const Tab(icon: Icon(Icons.support_agent), text: 'SUPPORT'),
            const Tab(icon: Icon(Icons.add_box), text: 'CREATE MATCH'),
            const Tab(icon: Icon(Icons.people), text: 'USERS'),
            const Tab(icon: Icon(Icons.qr_code), text: 'PAYMENT METHODS'),
            const Tab(icon: Icon(Icons.analytics), text: 'ANALYTICS'),
            const Tab(icon: Icon(Icons.card_giftcard), text: 'REFERRALS'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [


          // TAB 1: MATCHES
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('matches').snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
              
              // Keep deleted matches hidden, then group by status and sort each
              // group by the actual match time. Results/cancellations stay below live/upcoming.
              final activeMatches = snapshot.data!.docs.where((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return d['isDeleted'] != true;
              }).toList();
              int statusOrder(String? status) {
                switch ((status ?? '').toUpperCase()) {
                  case 'ONGOING': return 0;
                  case 'UPCOMING': return 1;
                  case 'RESULTED': return 2;
                  case 'CANCELLED': return 3;
                  default: return 4;
                }
              }
              activeMatches.sort((a, b) {
                final ad = a.data() as Map<String, dynamic>;
                final bd = b.data() as Map<String, dynamic>;
                final statusCompare = statusOrder(ad['status']?.toString()).compareTo(statusOrder(bd['status']?.toString()));
                if (statusCompare != 0) return statusCompare;
                final at = _parseMatchTime((ad['matchTime'] ?? '').toString());
                final bt = _parseMatchTime((bd['matchTime'] ?? '').toString());
                if (at == null && bt == null) return a.id.compareTo(b.id);
                if (at == null) return 1;
                if (bt == null) return -1;
                return at.compareTo(bt);
              });
              final visibleMatches = _selectedMatchStatus == 'ALL'
                  ? activeMatches
                  : activeMatches.where((doc) => ((doc.data() as Map<String, dynamic>)['status'] ?? '').toString().toUpperCase() == _selectedMatchStatus).toList();

              return Column(
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: Row(
                      children: ['ALL', 'ONGOING', 'UPCOMING', 'RESULTED', 'CANCELLED'].map((status) {
                        final selected = _selectedMatchStatus == status;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(status),
                            selected: selected,
                            selectedColor: AppColors.cyan,
                            backgroundColor: AppColors.surface,
                            labelStyle: TextStyle(color: selected ? Colors.black : AppColors.textSecondary, fontWeight: FontWeight.w800, fontSize: 11),
                            onSelected: (_) => setState(() => _selectedMatchStatus = status),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Expanded(
                    child: visibleMatches.isEmpty
                        ? const Center(child: Text('No matches in this status.', style: TextStyle(color: AppColors.textSecondary)))
                        : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: visibleMatches.length,
                itemBuilder: (ctx, i) {
                  final doc = visibleMatches[i];
                  final d = doc.data() as Map<String, dynamic>;
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 🔥 TITLE & BUTTONS (Overflow Fix)
                        Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            d['title'] ?? 'Match',
            style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 14),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text('CODE: ${doc.id}', style: const TextStyle(color: AppColors.cyan, fontSize: 10, fontWeight: FontWeight.w800)),
        ],
      ),
    ),
    const SizedBox(width: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), minimumSize: Size.zero), 
          icon: const Icon(Icons.copy, size: 14), 
          label: const Text('CLONE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10)), 
          onPressed: () async {
            final newId = 'BA-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
            try {
              await SecureBackend.instance.adminCloneMatch(sourceMatchId: doc.id, newMatchId: newId);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Match Cloned! Please edit the time.')));
            } catch (e) {
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
            }
          }
        ),
      ],
    ),
  ],
),
                        const SizedBox(height: 8),
                        // 🔥 STATUS & SLOTS
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Status: ${d['status']}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.cyan)),
                            Text('Slots: ${d['filledSlots'] ?? 0}/${d['totalSlots']}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.orange)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('Time: ${d['matchTime']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        const Divider(color: AppColors.cardBorder, height: 20),
                        
                        // 🔥 ACTION BUTTONS
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.red, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10)), 
                              onPressed: () async {
  try {
    await SecureBackend.instance.adminSoftDeleteMatch(doc.id);
    _logAdminAction('Deleted Match ${doc.id}');
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.green, content: Text('Match Deleted from Admin Panel!')));
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
  }
},
                              child: const Text('DELETE', style: TextStyle(fontSize: 11))
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10)), 
                              onPressed: () {
                                final reasonCtrl = TextEditingController();
                                showDialog(context: context, builder: (c) => AlertDialog(
                                  backgroundColor: AppColors.surface,
                                  title: const Text('CANCEL MATCH & REFUND'),
                                  content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason for cancellation')),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('BACK')),
                                    ElevatedButton(onPressed: () async {
                                      final reason = reasonCtrl.text.trim();
                                      if (reason.isEmpty) return;
                                      Navigator.pop(c);
                                      await SecureBackend.instance.adminCancelMatch(matchId: doc.id, reason: reason);
                                      
                                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.green, content: Text('Match Cancelled & Coins Refunded!')));
                                    }, child: const Text('CANCEL & REFUND'))
                                  ]
                                ));
                              }, 
                              child: const Text('CANCEL', style: TextStyle(fontSize: 11))
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10)), 
                              onPressed: d['status'] == 'UPCOMING' ? () async { try { await SecureBackend.instance.adminSetMatchLive(doc.id); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'))); } } : () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Match already live or completed!'))), 
                              child: const Text('SET LIVE', style: TextStyle(fontSize: 11))
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10)), 
                              onPressed: () {
                                final m = TournamentMatch(id: doc.id, title: d['title'] ?? '', mode: d['mode'] ?? '', map: d['map'] ?? '', version: 'FF MAX', banner: d['banner'] ?? 'assets/banner_01.png', prizePool: (d['prizePool'] as num?)?.toInt() ?? 0, perKill: (d['perKill'] as num?)?.toInt() ?? 0, entryFee: (d['entryFee'] as num?)?.toInt() ?? 0, totalSlots: (d['totalSlots'] as num?)?.toInt() ?? 48, filledSlots: (d['filledSlots'] as num?)?.toInt() ?? 0, matchTime: d['matchTime'] ?? '', scheduledAt: d['scheduledAt'] is Timestamp ? (d['scheduledAt'] as Timestamp).toDate() : null, status: d['status'] ?? 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD', resultNote: d['resultNote']);
                                Navigator.push(context, MaterialPageRoute(builder: (_) => MatchResultEntryScreen(match: m)));
                              }, 
                              child: const Text('RESULT', style: TextStyle(fontSize: 11))
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 10)), 
                              onPressed: () {
                                final m = TournamentMatch(id: doc.id, title: d['title'] ?? '', mode: d['mode'] ?? '', map: d['map'] ?? '', version: 'FF MAX', banner: d['banner'] ?? 'assets/banner_01.png', prizePool: (d['prizePool'] as num?)?.toInt() ?? 0, perKill: (d['perKill'] as num?)?.toInt() ?? 0, entryFee: (d['entryFee'] as num?)?.toInt() ?? 0, totalSlots: (d['totalSlots'] as num?)?.toInt() ?? 48, filledSlots: (d['filledSlots'] as num?)?.toInt() ?? 0, matchTime: d['matchTime'] ?? '', scheduledAt: d['scheduledAt'] is Timestamp ? (d['scheduledAt'] as Timestamp).toDate() : null, status: d['status'] ?? 'UPCOMING', roomId: 'TBD', roomPassword: 'TBD', resultNote: d['resultNote']);
                                _editMatchDialog(context, m);
                              }, 
                              child: const Text('EDIT', style: TextStyle(fontSize: 11))
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
                  ),
                ],
              );
            },
          ),
          
          // TAB 2: ALERTS
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const AdminAnalyticsCard(),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('PUSH NOTIFICATIONS', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 15)),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black),
                      onPressed: _showNotifyAllUsersDialog,
                      icon: const Icon(Icons.campaign),
                      label: const Text('NOTIFY ALL USERS'),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                      onPressed: _showNotifySpecificUsersDialog,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('NOTIFY SPECIFIC USERS'),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: Colors.black),
                      onPressed: _showNotifySpecificMatchPlayersDialog,
                      icon: const Icon(Icons.groups),
                      label: const Text('NOTIFY SPECIFIC MATCH PLAYERS'),
                    ),
                    const SizedBox(height: 6),
                    const Text('Announcements are saved in the app and queued for secure server-side push delivery.', style: TextStyle(color: AppColors.textMuted, fontSize: 10)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('ANNOUNCEMENT HISTORY', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.gold, fontSize: 16)),
              const SizedBox(height: 8),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('notifications')
                    .where('userId', isEqualTo: 'ALL')
                    .where('cat', isEqualTo: 'SYSTEM')
                    .orderBy('createdAt', descending: true)
                    .limit(30)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Announcement history is unavailable. Check the notification index and permissions.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    );
                  }
                  if (!snapshot.hasData) return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: PremiumLoadingView(compact: true)),
                  );
                  if (snapshot.data!.docs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('No announcements published yet.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    );
                  }
                  return Column(
                    children: snapshot.data!.docs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final createdAt = data['createdAt'];
                      final dateText = createdAt is Timestamp
                          ? createdAt.toDate().toLocal().toString().substring(0, 16)
                          : 'Recently published';
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((data['title'] ?? 'Announcement').toString(),
                                style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                            const SizedBox(height: 4),
                            Text((data['desc'] ?? '').toString(),
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            const SizedBox(height: 6),
                            Text(dateText, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text('PUSH DELIVERY STATUS', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.gold, fontSize: 16)),
              const SizedBox(height: 8),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('push_notifications')
                    .orderBy('createdAt', descending: true)
                    .limit(30)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Push delivery history is unavailable.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    );
                  }
                  if (!snapshot.hasData) return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: PremiumLoadingView(compact: true)),
                  );
                  if (snapshot.data!.docs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('No push jobs have been created yet.',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    );
                  }
                  return Column(
                    children: snapshot.data!.docs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final status = (data['status'] ?? 'UNKNOWN').toString().toUpperCase();
                      final statusColor = status == 'SENT'
                          ? AppColors.green
                          : (status == 'FAILED' || status == 'PARTIAL' || status == 'FAILED_REVIEW'
                              ? AppColors.red
                              : AppColors.orange);
                      final sent = (data['sentCount'] ?? data['successCount'] ?? 0).toString();
                      final failed = (data['failureCount'] ?? 0).toString();
                      final createdAt = data['createdAt'];
                      final dateText = createdAt is Timestamp
                          ? createdAt.toDate().toLocal().toString().substring(0, 16)
                          : 'Recently queued';
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text((data['title'] ?? 'Battle Arena Push').toString(),
                                    maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.textPrimary))),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                                  child: Text(status, style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.w900)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text('Sent: $sent  •  Failed: $failed  •  $dateText',
                                style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 16),
              const Text('PENDING OVERVIEW', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.gold, fontSize: 16)),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot>(stream: FirebaseFirestore.instance.collection('deposit_requests').where('status', isEqualTo: 'PENDING').snapshots(), builder: (ctx, snap) {
                return ListTile(leading: const Icon(Icons.arrow_downward, color: AppColors.cyan), title: Text('${snap.data?.docs.length ?? 0} Pending Deposits'), trailing: ElevatedButton(onPressed: () => _tabController.animateTo(2), child: const Text('VIEW')));
              }),
              StreamBuilder<QuerySnapshot>(stream: FirebaseFirestore.instance.collection('withdrawals').where('status', isEqualTo: 'PENDING').snapshots(), builder: (ctx, snap) {
                return ListTile(leading: const Icon(Icons.arrow_upward, color: AppColors.red), title: Text('${snap.data?.docs.length ?? 0} Pending Withdrawals'), trailing: ElevatedButton(onPressed: () => _tabController.animateTo(3), child: const Text('VIEW')));
              }),
              StreamBuilder<QuerySnapshot>(stream: FirebaseFirestore.instance.collection('support_tickets').where('status', isEqualTo: 'Submitted').snapshots(), builder: (ctx, snap) {
                return ListTile(leading: const Icon(Icons.support_agent, color: AppColors.orange), title: Text('${snap.data?.docs.length ?? 0} New Support Tickets'), trailing: ElevatedButton(onPressed: () => _tabController.animateTo(5), child: const Text('VIEW')));
              }),
            ],
          ),

          // TAB 3: DEPOSITS
          DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const TabBar(indicatorColor: AppColors.cyan, labelColor: AppColors.cyan, unselectedLabelColor: AppColors.textSecondary, tabs: [Tab(text: 'PENDING'), Tab(text: 'APPROVED'), Tab(text: 'REJECTED')]),
                Expanded(child: TabBarView(children: [_buildDepositList('PENDING'), _buildDepositList('APPROVED'), _buildDepositList('REJECTED')])),
              ],
            ),
          ),

          // TAB 4: WITHDRAWALS
          DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const TabBar(indicatorColor: AppColors.cyan, labelColor: AppColors.cyan, unselectedLabelColor: AppColors.textSecondary, tabs: [Tab(text: 'PENDING'), Tab(text: 'COMPLETED'), Tab(text: 'REJECTED')]),
                Expanded(child: TabBarView(children: [_buildWithdrawList('PENDING'), _buildWithdrawList('COMPLETED'), _buildWithdrawList('REJECTED')])),
              ],
            ),
          ),

          // TAB 5: RESULTS — cursor-paginated, ten records at a time.
          const AdminResultsList(),

          // TAB 6: SUPPORT
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('support_tickets').orderBy('createdAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
              if (snapshot.data!.docs.isEmpty) return const Center(child: Text('No support tickets found.'));
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (ctx, i) {
                  final doc = snapshot.data!.docs[i];
                  final d = doc.data() as Map<String, dynamic>;
                  final status = d['status'] ?? 'Submitted';
                  final isResolved = status == 'Resolved' || status == 'Rejected';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(d['ticketId'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.cyan)), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: isResolved ? AppColors.green.withOpacity(0.2) : AppColors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(4)), child: Text(status, style: TextStyle(color: isResolved ? AppColors.green : AppColors.orange, fontSize: 10, fontWeight: FontWeight.bold)))]),
                        const SizedBox(height: 6),
                        Text('Subject: ${d['subject']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('Desc: ${d['description']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        if (!isResolved) ...[
                          const SizedBox(height: 10),
                          Row(children: [Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.green, foregroundColor: Colors.black), onPressed: () => _showReplyDialog(ctx, doc), child: const Text('Resolve & Reply', style: TextStyle(fontSize: 12))))]),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          ),

          // TAB 7: CREATE MATCH
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('CREATE NEW TOURNAMENT', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.gold)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(value: _selectedCreateMode, decoration: InputDecoration(labelText: 'Select Game Mode', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), items: kGameModes.map((m) => DropdownMenuItem(value: m.title, child: Text(m.title))).toList(), onChanged: (val) => setState(() { _selectedCreateMode = val; if (val != null) _createMapCtrl.text = _defaultMapForMode(val); })),
                const SizedBox(height: 12),
                TextField(controller: _createTimeCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Match Time (e.g. Today, 09:00 PM)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _createTitleCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Match Title (e.g. Mega Bermuda Cup)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _createMapCtrl, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Map (e.g. Bermuda Full Map, CS Kalahari)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
                const SizedBox(height: 12),
                Row(children: [Expanded(child: TextField(controller: _createEntryCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Entry Fee (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder()))), const SizedBox(width: 12), Expanded(child: TextField(controller: _createPrizeCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Prize Pool (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())))]),
                const SizedBox(height: 12),
                Row(children: [Expanded(child: TextField(controller: _createPerKillCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Per Kill (Coins)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder()))), const SizedBox(width: 12), Expanded(child: TextField(controller: _createSlotsCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Total Slots (e.g. 48)', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())))]),
                const SizedBox(height: 24),
                SizedBox(height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black), onPressed: () async {
                  if (_selectedCreateMode == null || _createTimeCtrl.text.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill Mode and Time'))); return; }
                  try {
                    final parsedSchedule = _parseMatchTime(_createTimeCtrl.text.trim());
                    if (parsedSchedule == null) {
                      throw Exception('Match time format is not recognized. Use e.g. Today, 09:00 PM or Tomorrow, 09:00 PM.');
                    }
                    if (!parsedSchedule.isAfter(DateTime.now())) {
                      throw Exception('Match time must be in the future.');
                    }
                    final newId = 'BA-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                    final modeData = kGameModes.firstWhere((m) => m.title == _selectedCreateMode);
                    await SecureBackend.instance.adminCreateMatch(
                      matchId: newId,
                      title: _createTitleCtrl.text.trim().isEmpty ? '$_selectedCreateMode #$newId' : _createTitleCtrl.text.trim(),
                      mode: _selectedCreateMode!.toUpperCase(),
                      map: _createMapCtrl.text.trim().isEmpty ? _defaultMapForMode(_selectedCreateMode!) : _createMapCtrl.text.trim(),
                      matchTime: _createTimeCtrl.text.trim(), scheduledAt: parsedSchedule,
                      entryFee: int.tryParse(_createEntryCtrl.text) ?? 20,
                      prizePool: int.tryParse(_createPrizeCtrl.text) ?? 100,
                      perKill: int.tryParse(_createPerKillCtrl.text) ?? 10,
                      totalSlots: int.tryParse(_createSlotsCtrl.text) ?? _defaultSlotsForMode(_selectedCreateMode!),
                      banner: modeData.banner,
                    );
                    _createTimeCtrl.clear(); _createTitleCtrl.clear(); _createMapCtrl.clear(); _createEntryCtrl.clear(); _createPrizeCtrl.clear(); _createPerKillCtrl.clear(); _createSlotsCtrl.clear();
                    _logAdminAction('Created Match $newId');
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.green, content: Text('✅ Match Created Successfully!')));
                  } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Error: $e'))); }
                }, child: const Text('CREATE MATCH & PUBLISH LIVE', style: TextStyle(fontWeight: FontWeight.w900)))),
              ],
            ),
          ),

          // TAB 8: USERS
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(controller: _searchCtrl, onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()), style: const TextStyle(color: AppColors.textPrimary), decoration: InputDecoration(hintText: 'Search by Name, Email or Phone...', hintStyle: const TextStyle(color: AppColors.textMuted), prefixIcon: const Icon(Icons.search, color: AppColors.cyan), filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none))),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
                    final users = snapshot.data!.docs.where((doc) { final d = doc.data() as Map<String, dynamic>; if (d['role'] == 'admin') return false; final name = (d['name'] ?? '').toString().toLowerCase(); final email = (d['email'] ?? '').toString().toLowerCase(); final phone = (d['phone'] ?? '').toString().toLowerCase(); return name.contains(_searchQuery) || email.contains(_searchQuery) || phone.contains(_searchQuery); }).toList();
                    if (users.isEmpty) return const Center(child: Text('No users found.', style: TextStyle(color: AppColors.textSecondary)));

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: users.length,
                      itemBuilder: (context, i) {
                        final doc = users[i];
                        final d = doc.data() as Map<String, dynamic>;
                        bool isBlocked = d['isBlocked'] ?? false;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: isBlocked ? AppColors.red : AppColors.cardBorder)),
                          child: Row(
                            children: [
                              CircleAvatar(backgroundColor: isBlocked ? AppColors.red : AppColors.cyan, child: Icon(isBlocked ? Icons.block : Icons.person, color: Colors.black)),
                              const SizedBox(width: 12),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d['name'] ?? 'Warrior', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)), Text(d['email'] ?? '', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)), Text('Phone: ${d['phone'] ?? 'N/A'}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)), if (isBlocked && d['blockReason'] != null) Text('Reason: ${d['blockReason']}', style: const TextStyle(fontSize: 10, color: AppColors.red, fontWeight: FontWeight.bold))])),
                              IconButton(icon: const Icon(Icons.info_outline, color: AppColors.gold), onPressed: () => _showUserDetailsDialog(doc)),
                              Switch(value: isBlocked, activeColor: AppColors.red, onChanged: (val) async { if (val) { _showBlockReasonDialog(doc); } else { try { await SecureBackend.instance.adminSetUserBlocked(userId: doc.id, blocked: false); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.green, content: Text('User Unblocked!'))); } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text('Unblock failed: $e'))); } } }),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          // TAB 9: PAYMENT METHODS
          _buildPaymentMethodManager(),
          // TAB 10: ANALYTICS
          _buildAnalyticsDashboard(),
          // TAB 11: REFERRAL MANAGEMENT
          _buildReferralManagement(),

        ],
      ),
    );
  }

  Widget _buildAnalyticsDashboard() {
    final db=FirebaseFirestore.instance;
    return ListView(padding:const EdgeInsets.all(16),children:[
      Card(
        color: AppColors.surface,
        child: ListTile(
          leading: const Icon(Icons.leaderboard, color: AppColors.cyan),
          title: const Text('Rebuild leaderboard data'),
          subtitle: const Text('Backfill existing player statistics into the leaderboard projection.'),
          trailing: IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.cyan),
            onPressed: () async {
              try {
                var result = <String, dynamic>{};
                for (var page = 0; page < 25; page++) {
                  result = await SecureBackend.instance.adminBackfillLeaderboard();
                  if (result['alreadyRunning'] == true ||
                      result['alreadyCompleted'] == true ||
                      result['hasMore'] != true) {
                    break;
                  }
                }
                if (context.mounted) {
                  final message = result['alreadyRunning'] == true
                      ? 'Leaderboard rebuild is already running.'
                      : result['alreadyCompleted'] == true
                          ? 'Leaderboard is already up to date.'
                          : result['hasMore'] == true
                              ? 'Leaderboard rebuild paused; run again to continue.'
                              : 'Leaderboard refreshed: ${result['writtenTotal'] ?? result['written'] ?? 0} players.';
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                }
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Leaderboard refresh failed: $error')));
                }
              }
            },
          ),
        ),
      ),
      const Text('LIVE PLATFORM FINANCIAL ANALYTICS',style:TextStyle(color:AppColors.gold,fontWeight:FontWeight.w900)),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:db.collection('deposit_requests').snapshots(),
        builder:(context,snap){
          if(snap.hasError)return Text('Deposit analytics unavailable: ${snap.error}');
          if(!snap.hasData)return const LinearProgressIndicator();
          final now=DateTime.now(); final today=DateTime(now.year,now.month,now.day);
          final rows=snap.data!.docs.map((d)=>d.data()).toList();
          DateTime? dateOf(Map<String,dynamic> d){final v=d['timestamp']??d['createdAt'];return v is Timestamp?v.toDate():null;}
          double sum(Iterable<Map<String,dynamic>> list)=>list.fold<double>(0,(a,d)=>a+((d['amount'] is num)?(d['amount'] as num).toDouble():0));
          final todayRows=rows.where((d){final t=dateOf(d);return t!=null&&!t.isBefore(today);}).toList();
          final approved=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='APPROVED').toList();
          final pending=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='PENDING').toList();
          final rejected=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='REJECTED').toList();
          Widget line(String label,String value)=>Card(color:AppColors.surface,child:ListTile(title:Text(label),trailing:Text(value,style:const TextStyle(color:AppColors.gold,fontWeight:FontWeight.w900))));
          return Column(children:[
            line('Deposits approved • lifetime','₹${sum(approved).toStringAsFixed(0)}'),
            line('Approved deposit requests','${approved.length}'),
            line('Pending deposit amount','₹${sum(pending).toStringAsFixed(0)} • ${pending.length} requests'),
            line('Rejected deposit amount','₹${sum(rejected).toStringAsFixed(0)} • ${rejected.length} requests'),
            line('Deposits submitted today','₹${sum(todayRows).toStringAsFixed(0)} • ${todayRows.length} requests'),
          ]);
        },
      ),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:db.collection('withdrawals').snapshots(),
        builder:(context,snap){
          if(snap.hasError)return Text('Withdrawal analytics unavailable: ${snap.error}');
          if(!snap.hasData)return const LinearProgressIndicator();
          final now=DateTime.now();final today=DateTime(now.year,now.month,now.day);
          final rows=snap.data!.docs.map((d)=>d.data()).toList();
          DateTime? dateOf(Map<String,dynamic> d){final v=d['createdAt']??d['timestamp'];return v is Timestamp?v.toDate():null;}
          double sum(Iterable<Map<String,dynamic>> list)=>list.fold<double>(0,(a,d)=>a+((d['amount'] is num)?(d['amount'] as num).toDouble():0));
          final todayRows=rows.where((d){final t=dateOf(d);return t!=null&&!t.isBefore(today);}).toList();
          final paid=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='COMPLETED'||(d['status']??'').toString().toUpperCase()=='APPROVED').toList();
          final pending=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='PENDING').toList();
          final rejected=rows.where((d)=>(d['status']??'').toString().toUpperCase()=='REJECTED').toList();
          Widget line(String label,String value)=>Card(color:AppColors.surface,child:ListTile(title:Text(label),trailing:Text(value,style:const TextStyle(color:AppColors.gold,fontWeight:FontWeight.w900))));
          return Column(children:[
            line('Withdrawals paid • lifetime','₹${sum(paid).toStringAsFixed(0)}'),
            line('Pending withdrawals','₹${sum(pending).toStringAsFixed(0)} • ${pending.length} requests'),
            line('Rejected withdrawals','₹${sum(rejected).toStringAsFixed(0)} • ${rejected.length} requests'),
            line('Withdrawal requests today','₹${sum(todayRows).toStringAsFixed(0)} • ${todayRows.length} requests'),
          ]);
        },
      ),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:db.collection('users').snapshots(),
        builder:(context,snap){
          if(!snap.hasData)return const SizedBox.shrink();
          final now=DateTime.now();final today=DateTime(now.year,now.month,now.day);
          final users=snap.data!.docs.map((d)=>d.data()).toList();
          final fresh=users.where((u){final v=u['createdAt'];return v is Timestamp&&!v.toDate().isBefore(today);}).length;
          return Card(color:AppColors.surface,child:ListTile(title:const Text('Registered users • total / today'),trailing:Text('${users.length} / $fresh',style:const TextStyle(color:AppColors.gold,fontWeight:FontWeight.w900))));
        },
      ),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:db.collection('referral_claims').snapshots(),
        builder:(context,snap){
          if(!snap.hasData)return const SizedBox.shrink();
          final now=DateTime.now();final today=DateTime(now.year,now.month,now.day);
          final claims=snap.data!.docs.map((d)=>d.data()).toList();
          final countToday=claims.where((d){final v=d['createdAt'];return v is Timestamp&&!v.toDate().isBefore(today);}).length;
          final bonus=claims.where((d)=>(d['status']??'').toString().toUpperCase()=='REWARDED').fold<double>(0,(a,d)=>a+((d['bonus'] is num)?(d['bonus'] as num).toDouble():0));
          return Card(color:AppColors.surface,child:ListTile(title:const Text('Referral bonus • total / today count'),trailing:Text('${bonus.toStringAsFixed(0)} / $countToday',style:const TextStyle(color:AppColors.gold,fontWeight:FontWeight.w900))));
        },
      ),
      const Text('Totals are calculated from the currently readable Firestore request documents. Historical data missing timestamps is excluded from today totals.',style:TextStyle(fontSize:11,color:AppColors.textSecondary)),
    ]);
  }

  Widget _buildReferralManagement() {
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
      stream: FirebaseFirestore.instance.collection('referral_claims').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Referral data unavailable: ${snap.error}'));
        if (!snap.hasData) return const Center(child: PremiumLoadingView(compact: true));
        final docs = snap.data!.docs.toList()..sort((a,b) {
          final av = a.data()['createdAt']; final bv = b.data()['createdAt'];
          final at = av is Timestamp ? av.millisecondsSinceEpoch : 0;
          final bt = bv is Timestamp ? bv.millisecondsSinceEpoch : 0;
          return bt.compareTo(at);
        });
        if (docs.isEmpty) return const Center(child: Text('No referral records found.'));
        return ListView.builder(padding: const EdgeInsets.all(12), itemCount: docs.length, itemBuilder: (context,index) {
          final claim = docs[index].data();
          final referrerUid = (claim['referrerUid'] ?? '').toString();
          final referredUid = (claim['referredUid'] ?? docs[index].id).toString();
          return FutureBuilder<List<DocumentSnapshot<Map<String,dynamic>>>>(
            future: Future.wait([
              FirebaseFirestore.instance.collection('users').doc(referrerUid).get(),
              FirebaseFirestore.instance.collection('users').doc(referredUid).get(),
            ]),
            builder: (context, users) {
              final referrer = users.data != null ? (users.data![0].data() ?? {}) : <String,dynamic>{};
              final referred = users.data != null ? (users.data![1].data() ?? {}) : <String,dynamic>{};
              return Card(color: AppColors.surface, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('REFERRAL • ${claim['bonus'] ?? 0} BONUS COINS', style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text('Referrer: ${referrer['name'] ?? 'Loading…'}  •  UID: $referrerUid'),
                Text('Phone: ${referrer['phone'] ?? '—'}  •  Email: ${referrer['email'] ?? '—'}'),
                const Divider(),
                Text('Joined user: ${referred['name'] ?? 'Loading…'}  •  UID: $referredUid'),
                Text('Phone: ${referred['phone'] ?? '—'}  •  Email: ${referred['email'] ?? '—'}'),
                Text('Referral code: ${claim['code'] ?? '—'}'),
                Text('Registration: ${claim['createdAt'] is Timestamp ? (claim['createdAt'] as Timestamp).toDate().toLocal().toString() : '—'}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ])));
            },
          );
        });
      },
    );
  }

  Widget _buildPaymentMethodManager() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('deposit_payment_methods').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('Unable to load payment methods: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
        final docs = snapshot.data!.docs.toList()..sort((a,b) => ((b.data() as Map)['isPrimary'] == true ? 1 : 0).compareTo((a.data() as Map)['isPrimary'] == true ? 1 : 0));
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('ACTIVE PAYMENT METHODS', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.gold)),
          const SizedBox(height: 8),
          const Text('Add multiple UPI IDs. Players can select an active method during deposit.', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          ElevatedButton.icon(onPressed: () => _showPaymentMethodDialog(), icon: const Icon(Icons.add), label: const Text('ADD PAYMENT METHOD')),
          const SizedBox(height: 12),
          if (docs.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No payment methods configured.')),
          ...docs.map((doc) {
            final d = doc.data() as Map<String,dynamic>;
            final enabled = d['active'] == true;
            final primary = d['isPrimary'] == true;
            return Card(color: AppColors.surface, child: ListTile(
              leading: Icon(Icons.account_balance_wallet, color: enabled ? AppColors.cyan : AppColors.textMuted),
              title: Text((d['name'] ?? 'UPI').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${d['upiId'] ?? ''}  •  ${enabled ? 'ACTIVE' : 'INACTIVE'}${primary ? '  •  PRIMARY' : ''}'),
              isThreeLine: false,
              trailing: Wrap(spacing: 4, children: [
                IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit, color: AppColors.cyan), onPressed: () => _showPaymentMethodDialog(docId: doc.id, data: d)),
                if (enabled) IconButton(tooltip: 'Deactivate', icon: const Icon(Icons.pause_circle, color: AppColors.red), onPressed: () async { try { await SecureBackend.instance.adminDeactivatePaymentMethod(doc.id); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment method deactivated.'))); } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'))); } }),
              ]),
            ));
          }),
        ]);
      },
    );
  }

  Future<void> _showPaymentMethodDialog({String? docId, Map<String,dynamic>? data}) async {
    final name = TextEditingController(text: data?['name']?.toString() ?? '');
    final upi = TextEditingController(text: data?['upiId']?.toString() ?? '');
    bool active = data?['active'] != false;
    bool primary = data?['isPrimary'] == true;
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(docId == null ? 'ADD UPI METHOD' : 'EDIT UPI METHOD'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Display name (e.g. UPI 1)')),
        TextField(controller: upi, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'UPI ID')),
        SwitchListTile(value: active, onChanged: (v) => setDialogState(() => active = v), title: const Text('Active')),
        CheckboxListTile(value: primary, onChanged: (v) => setDialogState(() => primary = v == true), title: const Text('Set as primary')),
        const Text('Personal payee name is not displayed in this app.', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CANCEL')), ElevatedButton(onPressed: () async {
        if (name.text.trim().isEmpty || upi.text.trim().isEmpty) return;
        Navigator.pop(dialogContext);
        try {
          await SecureBackend.instance.adminSavePaymentMethod(id: docId ?? '', name: name.text.trim(), upiId: upi.text.trim(), active: active, isPrimary: primary);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment method saved.')));
        } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e'))); }
      }, child: const Text('SAVE'))],
    )));
    name.dispose(); upi.dispose();
  }

    Widget _buildDepositList(String status) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('deposit_requests').where('status', isEqualTo: status).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('Deposit search failed: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
        final needle = _depositSearch.trim().toLowerCase();
        final docs = snapshot.data!.docs.where((doc) {
          if (needle.isEmpty) return true;
          final d = doc.data() as Map<String,dynamic>;
          return ['utr','userName','userPhone','userEmail','userId','paymentMethodId'].any((key) => (d[key] ?? '').toString().toLowerCase().contains(needle));
        }).toList()..sort((a,b) {
          final da=a.data() as Map, db=b.data() as Map;
          final ta=da['timestamp'] ?? da['createdAt']; final tb=db['timestamp'] ?? db['createdAt'];
          final ma=ta is Timestamp ? ta.millisecondsSinceEpoch : 0;
          final mb=tb is Timestamp ? tb.millisecondsSinceEpoch : 0;
          return mb.compareTo(ma);
        });
        return ListView(padding: const EdgeInsets.all(16), children: [
          TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search UTR, UID, name, phone or email'), onChanged: (v) => setState(() => _depositSearch=v)),
          const SizedBox(height: 8),
          Text('${docs.length} matching $status deposit requests'),
          const SizedBox(height: 8),
          if(docs.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No matching deposit requests.')),
          ...docs.map((doc) {
            final data=doc.data() as Map<String,dynamic>;
            final amount=data['amount'] ?? 0;
            final utr=data['utr'] ?? '---';
            final userName=data['userName'] ?? 'Warrior';
            final userPhone=data['userPhone'] ?? '---';
            final base64Img=data['screenshotBase64'] as String?;
            return Container(
              margin: const EdgeInsets.only(bottom:12), padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color:AppColors.surface,borderRadius:BorderRadius.circular(12),border:Border.all(color:status=='APPROVED'?AppColors.green:(status=='REJECTED'?AppColors.red:AppColors.gold))),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(userName,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:14)),Text(status,style:const TextStyle(fontWeight:FontWeight.w900))]),
                Text('Phone: $userPhone • Amount: $amount Coins',style:const TextStyle(color:AppColors.gold,fontWeight:FontWeight.bold)),
                Text('UTR Ref: $utr',style:const TextStyle(fontSize:12,color:AppColors.cyan)),
                if(data['paymentMethodSnapshot'] is Map) Text('Paid via: ${(data['paymentMethodSnapshot'] as Map)['name'] ?? (data['paymentMethodSnapshot'] as Map)['upiId'] ?? 'UPI'}',style:const TextStyle(fontSize:11,color:AppColors.textSecondary)),
                const SizedBox(height:10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(icon:const Icon(Icons.image,size:16),label:const Text('View Screenshot'),onPressed:()=>_viewScreenshotDialog(context,base64Img,utr,amount.toString(),userName,(data['screenshotName'] ?? 'Payment_Proof.jpg').toString())),
                    if(status=='PENDING') ...[
                      ElevatedButton(onPressed:()=>_promptAdminPassword('Deposit',()=>_approveDeposit(context,doc)),child:const Text('APPROVE')),
                      ElevatedButton(style:ElevatedButton.styleFrom(backgroundColor:AppColors.red),onPressed:()=>_showRejectReasonDialog('Deposit',doc),child:const Text('REJECT')),
                    ],
                  ],
                ),
              ]),
            );
          }),
        ]);
      },
    );
  }

  Widget _buildWithdrawList(String status) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('withdrawals').where('status', isEqualTo: status).snapshots(),
      builder: (ctx,snap) {
        if(snap.hasError) return Center(child:Text('Withdrawal search failed: ${snap.error}'));
        if(!snap.hasData) return const Center(child:PremiumLoadingView(compact:true));
        final needle=_withdrawSearch.trim().toLowerCase();
        final docs=snap.data!.docs.where((doc){
          if(needle.isEmpty) return true;
          final d=doc.data() as Map<String,dynamic>;
          return ['upiId','userEmail','userId','userName','userPhone'].any((key)=>(d[key]??'').toString().toLowerCase().contains(needle));
        }).toList()..sort((a,b){
          final da=a.data() as Map,db=b.data() as Map;
          final ta=da['createdAt']; final tb=db['createdAt'];
          final ma=ta is Timestamp?ta.millisecondsSinceEpoch:0;
          final mb=tb is Timestamp?tb.millisecondsSinceEpoch:0;
          return mb.compareTo(ma);
        });
        return ListView(padding:const EdgeInsets.all(16),children:[
          TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search UPI ID, UID, name, phone or email'),onChanged:(v)=>setState(()=>_withdrawSearch=v)),
          const SizedBox(height:8),
          Text('${docs.length} matching $status withdrawal requests'),
          const SizedBox(height:8),
          if(docs.isEmpty) const Padding(padding:EdgeInsets.all(24),child:Text('No matching withdrawal requests.')),
          ...docs.map((doc){
            final d=doc.data() as Map<String,dynamic>;
            final upiId=d['upiId']??'---'; final amount=d['amount']??0;
            return Container(
              margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(14),
              decoration:BoxDecoration(color:AppColors.surface,borderRadius:BorderRadius.circular(12),border:Border.all(color:status=='COMPLETED'?AppColors.green:(status=='REJECTED'?AppColors.red:AppColors.gold))),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Payout: $amount Coins',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16,color:AppColors.gold)),Text(status)]),
                Text('User Email: ${d['userEmail']??'—'}',style:const TextStyle(fontSize:12,color:AppColors.textSecondary)),
                Row(children:[Expanded(child:Text('Send to UPI: $upiId',style:const TextStyle(fontWeight:FontWeight.bold,color:AppColors.cyan))),IconButton(icon:const Icon(Icons.copy,size:16,color:AppColors.cyan),onPressed:(){Clipboard.setData(ClipboardData(text:upiId.toString()));ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('UPI ID Copied!')));})]),
                if(status=='PENDING') Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(style:ElevatedButton.styleFrom(backgroundColor:AppColors.green,foregroundColor:Colors.black),onPressed:()=>_promptAdminPassword('Withdrawal',()=>_approveWithdrawal(context,doc)),child:const Text('MARK AS PAID')),
                    ElevatedButton(style:ElevatedButton.styleFrom(backgroundColor:AppColors.red),onPressed:()=>_showRejectReasonDialog('Withdrawal',doc),child:const Text('REJECT & REFUND')),
                  ],
                ),
              ]),
            );
          }),
        ]);
      },
    );
  }

  void _showBlockReasonDialog(DocumentSnapshot doc) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('BLOCK USER', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.bold)),
        content: TextField(controller: reasonCtrl, maxLines: 3, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Reason for Blocking', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.red, foregroundColor: Colors.white), onPressed: () async { final reason = reasonCtrl.text.trim(); if (reason.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a reason.'))); return; } await SecureBackend.instance.adminSetUserBlocked(userId: doc.id, blocked: true, reason: reason); if (ctx.mounted) { Navigator.pop(ctx); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: AppColors.red, content: Text('User Blocked!'))); } }, child: const Text('BLOCK USER')),
        ],
      ),
    );
  }

  void _showUserDetailsDialog(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('USER DETAILS', style: TextStyle(color: AppColors.gold)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Name: ${d['name']}'), Text('Email: ${d['email']}'),
          SelectableText('UID: ${doc.id}', style: const TextStyle(color: AppColors.cyan, fontSize: 11)),
          Text('Deposit: ${d['depositBalance'] ?? 0} Coins', style: const TextStyle(color: AppColors.gold)),
          Text('Winning: ${d['winningBalance'] ?? 0} Coins', style: const TextStyle(color: AppColors.green)),
          Text('System: ${d['systemBalance'] ?? 0} Coins', style: const TextStyle(color: AppColors.orange)),
          Text('Matches: ${d['totalMatches'] ?? 0}'), Text('Kills: ${d['totalKills'] ?? 0}'),
        ]),
        actions: [
          TextButton(onPressed: () { Clipboard.setData(ClipboardData(text: doc.id)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User UID copied.'))); }, child: const Text('COPY UID')),
          TextButton(onPressed: () => _showAdjustCoinsDialog(doc), child: const Text('ADJUST COINS')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CLOSE')),
        ]
      )
    );
  }
}

class MatchResultEntryScreen extends StatefulWidget {
  final TournamentMatch match;
  const MatchResultEntryScreen({super.key, required this.match});
  @override
  State<MatchResultEntryScreen> createState() => _MatchResultEntryScreenState();
}

class _MatchResultEntryScreenState extends State<MatchResultEntryScreen> {
  bool _isProcessing = false;
  final TextEditingController _resultNoteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _resultNoteCtrl.text = widget.match.resultNote ?? '';
  }

  @override
  void dispose() {
    _resultNoteCtrl.dispose();
    super.dispose();
  }

  void _submitResults(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> entries,
    Map<String, TextEditingController> killsCtrl,
    Map<String, TextEditingController> prizeCtrl,
    Map<String, TextEditingController> rankCtrl,
  ) async {
    setState(() => _isProcessing = true);
    try {
      final results = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final doc in entries) {
        final data = doc.data();
        final userId = (data['userId'] ?? '').toString();
        if (userId.isEmpty || !seen.add(userId)) continue;
        final kills = int.tryParse(killsCtrl[doc.id]?.text ?? '0') ?? 0;
        final prize = double.tryParse(prizeCtrl[doc.id]?.text ?? '0') ?? 0;
        final rank = int.tryParse(rankCtrl[doc.id]?.text ?? '0') ?? 0;
        if (kills < 0 || prize < 0 || rank < 0) {
          throw Exception('Kills, prize and rank cannot be negative.');
        }
        results.add({'userId': userId, 'kills': kills, 'prize': prize, 'rank': rank});
      }
      if (results.isEmpty) throw Exception('No valid player results were entered.');
      await SecureBackend.instance.adminSettleMatch(
        matchId: widget.match.id,
        resultNote: _resultNoteCtrl.text.trim(),
        results: results,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.green,
          content: Text('Match results securely published and rewards distributed.'),
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: AppColors.red,
        content: Text('Result settlement failed: $e'),
      ));
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('MANAGE RESULT'), backgroundColor: AppColors.surface),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('match_entries').where('matchId', isEqualTo: widget.match.id).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
          final entries = _deduplicateMatchEntryDocs(snapshot.data!.docs);
          if (entries.isEmpty) return const Center(child: Text('No players joined this match.'));

          final Map<String, TextEditingController> killsCtrl = {};
          final Map<String, TextEditingController> prizeCtrl = {};
          final Map<String, TextEditingController> rankCtrl = {};
          for (var doc in entries) { 
            if (!killsCtrl.containsKey(doc.id)) { 
              final data = doc.data(); 
              killsCtrl[doc.id] = TextEditingController(text: (data['kills'] ?? 0).toString()); 
              prizeCtrl[doc.id] = TextEditingController(text: (data['prizeWon'] ?? 0).toString()); 
              rankCtrl[doc.id] = TextEditingController(text: (data['rank'] ?? 0).toString());
            } 
          }

          return Column(
            children: [
              Container(padding: const EdgeInsets.all(16), color: AppColors.surfaceLight, child: const Row(children: [Icon(Icons.info_outline, color: AppColors.gold), SizedBox(width: 8), Expanded(child: Text('Enter Kills, Prize Coins, and Rank for players. Add an optional note for this match result below.', style: TextStyle(fontSize: 12)))])),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _resultNoteCtrl,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 500,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Result Note (optional)',
                    hintText: 'Write any important update about this match result...',
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16), itemCount: entries.length,
                  itemBuilder: (ctx, i) {
                    final doc = entries[i]; final d = doc.data();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
                      child: Column(children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(d['ign'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.cyan)), Text('Slot: ${d['slot']}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted))]),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: TextField(controller: rankCtrl[doc.id], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rank', isDense: true, border: OutlineInputBorder()))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: killsCtrl[doc.id], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kills', isDense: true, border: OutlineInputBorder()))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: prizeCtrl[doc.id], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Prize Coins', isDense: true, border: OutlineInputBorder()))),
                        ]),
                      ]),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(width: double.infinity, height: 50, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.green, foregroundColor: Colors.black), onPressed: _isProcessing ? null : () => _submitResults(entries, killsCtrl, prizeCtrl, rankCtrl), child: _isProcessing ? const SizedBox(width: 92, height: 5, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8)))) : const Text('FINALIZE & DISTRIBUTE COINS', style: TextStyle(fontWeight: FontWeight.w900)))),
              ),
            ],
          );
        },
      ),
    );
  }
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int _selectedFilter = 0;

  Widget _buildFilterPill(String label, int filter) {
    final selected = _selectedFilter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.cyan,
      backgroundColor: AppColors.surfaceLight,
      labelStyle: TextStyle(
        color: selected ? Colors.black : AppColors.textSecondary,
        fontWeight: FontWeight.w800,
        fontSize: 11,
      ),
      onSelected: (_) => setState(() => _selectedFilter = filter),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('TOP PLAYERS LEADERBOARD', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppColors.surface,
            child: Row(children: [
              _buildFilterPill('MOST KILLS', 0),
              const SizedBox(width: 8),
              _buildFilterPill('TOP EARNERS', 1),
            ]),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('leaderboard').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Leaderboard could not be loaded: ${snapshot.error}', style: const TextStyle(color: AppColors.textSecondary)),
                  ));
                }
                if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));

                List<LeaderboardEntry> realList = [];
                for (var doc in snapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final kills = (data['totalKills'] as num?)?.toInt() ?? 0;
                  final won = ((data['totalWonCoins'] as num?)?.toDouble() ?? 0).toInt();
                  if (_selectedFilter == 1 && won <= 0) continue;
                  realList.add(LeaderboardEntry(
                    rank: 0,
                    name: data['displayName'] ?? 'Warrior',
                    kills: kills,
                    won: won,
                    avatar: '⚡',
                  ));
                }

                if (_selectedFilter == 0) {
                  realList.sort((a, b) {
                    final killsOrder = b.kills.compareTo(a.kills);
                    return killsOrder != 0 ? killsOrder : b.won.compareTo(a.won);
                  });
                } else {
                  realList.sort((a, b) {
                    final earningsOrder = b.won.compareTo(a.won);
                    return earningsOrder != 0 ? earningsOrder : b.kills.compareTo(a.kills);
                  });
                }

                realList = realList.take(10).toList();

                for (int i = 0; i < realList.length; i++) { 
                  realList[i] = LeaderboardEntry(rank: i + 1, name: realList[i].name, kills: realList[i].kills, won: realList[i].won, avatar: i == 0 ? '👑' : (i == 1 ? '🥈' : (i == 2 ? '🥉' : '⚡'))); 
                }

                if (realList.isEmpty) return const Center(child: Text('No players data available yet.', style: TextStyle(color: AppColors.textSecondary)));

                final top1 = realList.isNotEmpty ? realList[0] : null; 
                final top2 = realList.length > 1 ? realList[1] : null; 
                final top3 = realList.length > 2 ? realList[2] : null; 
                final podiumReady = top1 != null && top2 != null && top3 != null;
                final rest = realList.length > 3 ? realList.sublist(3) : <LeaderboardEntry>[];
                final rowsToShow = podiumReady ? rest : realList;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (podiumReady)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10), 
                        margin: const EdgeInsets.only(bottom: 20), 
                        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)]), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cardBorder)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          _buildPodiumItem(top2, '🥈 Rank 2', const Color(0xFFCBD5E1), 80), 
                          _buildPodiumItem(top1, '👑 Rank 1', AppColors.gold, 110, isFirst: true), 
                          _buildPodiumItem(top3, '🥉 Rank 3', const Color(0xFFD97706), 75),
                        ]),
                      ),
                    ...rowsToShow.map((p) => Container(
                      margin: const EdgeInsets.only(bottom: 8), 
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), 
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
                      child: Row(children: [
                        Container(width: 28, height: 28, decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(6)), child: Center(child: Text('#${p.rank}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textSecondary)))),
                        const SizedBox(width: 12), 
                        Text(p.avatar, style: const TextStyle(fontSize: 22)), 
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)), 
                          Text('${p.kills} Kills', style: const TextStyle(color: AppColors.textMuted, fontSize: 11))
                        ])),
                        Text('${p.won} Coins Won', style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 13)),
                      ]),
                    )),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumItem(LeaderboardEntry p, String rankLabel, Color color, double height, {bool isFirst = false}) {
    return Column(children: [
      if (isFirst) const Icon(Icons.military_tech, color: AppColors.gold, size: 28), 
      Text(p.avatar, style: TextStyle(fontSize: isFirst ? 36 : 28)), 
      const SizedBox(height: 4), 
      Text(p.name, style: TextStyle(fontWeight: FontWeight.w900, fontSize: isFirst ? 14 : 12, color: isFirst ? AppColors.gold : AppColors.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis), 
      Text('${p.won} Coins Won', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)), 
      const SizedBox(height: 8), 
      Container(width: isFirst ? 90 : 75, height: height, decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: const BorderRadius.vertical(top: Radius.circular(8)), border: Border.all(color: color)), child: Center(child: Text(rankLabel, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11))))
    ]);
  }
}

class EarnScreen extends StatelessWidget {
  const EarnScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('REFER & EARN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: StreamBuilder<DocumentSnapshot>(
        stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          String referralCode = '';
          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            final storedCode = (data['myReferralCode'] ?? '').toString().trim().toUpperCase();
            if (storedCode.isNotEmpty) referralCode = storedCode;
          }
          final hasReferralCode = referralCode.isNotEmpty;
          final referralCodeLabel = hasReferralCode
              ? referralCode
              : snapshot.connectionState == ConnectionState.waiting
                  ? 'LOADING…'
                  : 'CODE UNAVAILABLE';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(22), 
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.gold.withOpacity(0.6)), boxShadow: [BoxShadow(color: AppColors.gold.withOpacity(0.15), blurRadius: 22, spreadRadius: 2)]),
                  child: Column(children: [
                    const Icon(Icons.emoji_events, size: 64, color: AppColors.gold), 
                    const SizedBox(height: 12), 
                    Text('INVITE YOUR FRIENDS', textAlign: TextAlign.center, style: GoogleFonts.orbitron(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.gold)), 
                    const SizedBox(height: 8), 
                    const Text('Share your unique referral code with your friends. Play together and dominate the arena!', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
                    const SizedBox(height: 20),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cyan)), child: Row(children: [Expanded(child: Text(referralCodeLabel, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.cyan, letterSpacing: 3), overflow: TextOverflow.ellipsis)), const SizedBox(width: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black), icon: const Icon(Icons.copy, size: 16), label: const Text('COPY', style: TextStyle(fontWeight: FontWeight.bold)), onPressed: hasReferralCode ? () { Clipboard.setData(ClipboardData(text: referralCode)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Referral Code Copied!'))); } : null)])),
                  ]),
                ),
                const SizedBox(height: 16),
                FutureBuilder<Map<String, dynamic>>(
                  future: user == null ? null : SecureBackend.instance.getReferralStats(),
                  builder: (context, stats) {
                    final data = stats.data ?? const <String, dynamic>{};
                    final total = (data['totalReferrals'] as num?)?.toInt() ?? 0;
                    final today = (data['todayReferrals'] as num?)?.toInt() ?? 0;
                    final coins = (data['coinsEarned'] as num?)?.toInt() ?? 0;
                    final loading = stats.connectionState == ConnectionState.waiting;
                    final totalLabel = stats.hasError ? '—' : (loading ? '…' : total.toString());
                    final todayLabel = stats.hasError ? '—' : (loading ? '…' : today.toString());
                    final coinsLabel = stats.hasError ? '—' : (loading ? '…' : coins.toString());
                    return Row(children: [
                      Expanded(child: _buildReferralMetric('TOTAL REFERRALS', totalLabel, AppColors.cyan)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildReferralMetric("TODAY'S REFERRALS", todayLabel, AppColors.gold)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildReferralMetric('COINS EARNED', coinsLabel, AppColors.green)),
                    ]);
                  },
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)), icon: const Icon(Icons.share, size: 18), label: const Text('WhatsApp Share', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), onPressed: () => openExternalUrl(context, 'https://wa.me/?text=${Uri.encodeComponent('Join Battle Arena Esports with code: $referralCode and compete for cash prizes!\nDownload: ${AppConfig.referralShareUrl}')}'))),
                  const SizedBox(width: 10),
                  Expanded(child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0088CC), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)), icon: const Icon(Icons.send, size: 18), label: const Text('Telegram Share', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), onPressed: () { Clipboard.setData(ClipboardData(text: 'Battle Arena Tournament referral code: $referralCode\nJoin here: ${AppConfig.referralShareUrl}')); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Telegram invite link copied!'))); })),
                ]),
                const SizedBox(height: 24),
                Align(alignment: Alignment.centerLeft, child: Text('HOW TO INVITE', style: GoogleFonts.orbitron(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary))),
                const SizedBox(height: 12),
                _buildStepCard('1', 'Share Your Code', 'Invite friends by sharing your unique code $referralCode.'),
                _buildStepCard('2', 'Friend Registers', 'Your friend installs Battle Arena and enters your referral code during sign up.'),
                _buildStepCard('3', 'Play Together', 'Play tournaments together and dominate the arena!'),
                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildReferralMetric(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
        const SizedBox(height: 4),
        Text(label, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
      ]),
    );
  }

  Widget _buildStepCard(String step, String title, String desc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10), 
      padding: const EdgeInsets.all(14), 
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 28, height: 28, decoration: BoxDecoration(color: AppColors.cyan.withOpacity(0.2), shape: BoxShape.circle), child: Center(child: Text(step, style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w900)))), 
        const SizedBox(width: 12), 
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)), 
          const SizedBox(height: 4), 
          Text(desc, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.3))
        ]))
      ]),
    );
  }
}

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  Future<void> _showAdminPasswordDialog(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdTokenResult(true);
      if (token.claims?['admin'] == true) {
        if (context.mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen()));
        }
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.red,
          content: Text('This account is not authorized for Admin Panel.'),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.red,
          content: Text('Admin verification failed: $e'),
        ));
      }
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.red.withOpacity(0.8), width: 1.5), boxShadow: [BoxShadow(color: AppColors.red.withOpacity(0.25), blurRadius: 25, spreadRadius: 2)]),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.red.withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: AppColors.red)), child: const Icon(Icons.logout, color: AppColors.red, size: 36)),
              const SizedBox(height: 16),
              Text('CONFIRM LOGOUT', textAlign: TextAlign.center, style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.red, letterSpacing: 1)),
              const SizedBox(height: 10),
              const Text('Are you sure you want to logout from Battle Arena?', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4)),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.cardBorder), foregroundColor: AppColors.textPrimary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)), onPressed: () => Navigator.pop(ctx), child: const Text('NO, STAY', style: TextStyle(fontWeight: FontWeight.bold)))),
                const SizedBox(width: 12),
                Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.red, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)), onPressed: () async { Navigator.pop(ctx); await FirebaseAuth.instance.signOut(); appNavigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false); }, child: const Text('YES, LOGOUT', style: TextStyle(fontWeight: FontWeight.bold)))),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('SETTINGS & MENU', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: StreamBuilder<DocumentSnapshot>(
        stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          String userName = 'Warrior';
          bool isAdmin = user?.email?.toLowerCase().trim() == AppConfig.adminEmail.toLowerCase().trim();
          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            userName = data['name'] ?? user?.email?.split('@').first ?? 'Warrior';
            if (data['role'] == 'admin' || data['isAdmin'] == true) isAdmin = true;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: isAdmin ? AppColors.gold : AppColors.cardBorder)),
                child: Row(children: [CircleAvatar(radius: 26, backgroundColor: isAdmin ? AppColors.gold : AppColors.cyan, child: Icon(isAdmin ? Icons.admin_panel_settings : Icons.person, color: Colors.black, size: 30)), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Text(userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), if (isAdmin) ...[const SizedBox(width: 6), Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)), child: const Text('ADMIN', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 9)))]]), Text(user?.email ?? '', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)), Text('UID: ${user?.uid.substring(0, 8) ?? '---'}', style: const TextStyle(color: AppColors.cyan, fontSize: 11))])),]),
              ),
              const SizedBox(height: 16),
              if (isAdmin) ...[Container(margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF2E1065), Color(0xFF1E1B4B)]), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.gold, width: 1.5), boxShadow: [BoxShadow(color: AppColors.gold.withOpacity(0.2), blurRadius: 10, spreadRadius: 1)]), child: ListTile(leading: const Icon(Icons.admin_panel_settings, color: AppColors.gold, size: 28), title: const Text('ADMIN CONTROL PANEL', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1.1)), subtitle: const Text('Manage Matches, Deposits & Prizes', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)), trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.gold), onTap: () => _showAdminPasswordDialog(context)))],
              _buildTile(context, Icons.account_circle, 'My Profile', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()))),
              _buildTile(context, Icons.account_balance_wallet, 'My Wallet & Passbook', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
              _buildTile(context, Icons.receipt_long, 'Deposit & Withdrawal Statement', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionStatementScreen()))),
              _buildTile(context, Icons.sports_esports, 'My Matches', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyMatchesScreen()))),
              _buildTile(context, Icons.query_stats, 'Game Statistics', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatisticsScreen()))),
              _buildTile(context, Icons.report_problem, 'Issue Report & Support Tickets', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IssueReportScreen()))),
              _buildTile(context, Icons.warning_amber, 'Important Notice & Anti-Cheat', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NoticeScreen()))),
              _buildTile(context, Icons.info_outline, 'About Us & Mission', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
              _buildTile(context, Icons.support_agent, 'Contact Us & Help Center', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactScreen()))),
              _buildTile(context, Icons.help_outline, 'Frequently Asked Questions (FAQ)', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FaqScreen()))),
              _buildTile(context, Icons.privacy_tip_outlined, 'Privacy Policy', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyScreen()))),
              _buildTile(context, Icons.gavel, 'Terms & Conditions', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsScreen()))),
              const SizedBox(height: 10),
              _buildTile(context, Icons.logout, 'Logout', () => _showLogoutDialog(context), color: AppColors.red),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTile(BuildContext context, IconData icon, String title, VoidCallback onTap, {Color color = AppColors.textPrimary}) {
    return Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)), child: ListTile(leading: Icon(icon, color: color == AppColors.red ? AppColors.red : AppColors.cyan), title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)), trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted), onTap: onTap));
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('MY PROFILE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: StreamBuilder<DocumentSnapshot>(
        stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          String name = 'Warrior', phone = 'Not provided', referralCode = '';
          int totalMatches = 0, totalWins = 0;
          double system = 0, deposit = 0, winning = 0, totalWonCoins = 0;

          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            name = data['name'] ?? user?.email?.split('@').first ?? 'Warrior';
            phone = data['phone'] ?? 'Not provided';
            referralCode = (data['myReferralCode'] ?? data['username'] ?? name).toString().toUpperCase();
            totalMatches = ((data['totalMatchesPlayed'] ?? data['totalMatches'] ?? 0) as num).toInt();
            totalWins = ((data['totalWins'] ?? 0) as num).toInt();
            system = ((data['systemBalance'] ?? 0) as num).toDouble();
            deposit = ((data['depositBalance'] ?? 0) as num).toDouble();
            winning = ((data['winningBalance'] ?? 0) as num).toDouble();
            totalWonCoins = ((data['totalWonCoins'] ?? 0) as num).toDouble();
          }
          final winRate = totalMatches > 0 ? ((totalWins / totalMatches) * 100).toStringAsFixed(1) : '0.0';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Center(
                  child: Stack(alignment: Alignment.bottomRight, children: [
                    Container(width: 90, height: 90, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.cyan, width: 2), color: AppColors.surface), child: const Center(child: Icon(Icons.person, size: 54, color: AppColors.cyan))),
                    Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle), child: const Icon(Icons.verified, size: 18, color: Colors.black)),
                  ]),
                ),
                const SizedBox(height: 10),
                Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: AppColors.cyan.withOpacity(0.15), borderRadius: BorderRadius.circular(12)), child: const Text('VERIFIED WARRIOR • FAIR PLAY ACTIVE', style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.bold, fontSize: 11))),
                const SizedBox(height: 24),
                
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _buildMiniStat('${deposit.toStringAsFixed(0)}', 'Deposit', AppColors.gold),
                    _buildMiniStat('${winning.toStringAsFixed(0)}', 'Winning', AppColors.green),
                    _buildMiniStat('${system.toStringAsFixed(0)}', 'System', AppColors.orange),
                  ]),
                ),
                const SizedBox(height: 16),

                _buildLockedField('In-Game Nickname', name, Icons.sports_esports),
                _buildLockedField('Registered Email', user?.email ?? 'Not available', Icons.email),
                _buildLockedField('Mobile Number', phone, Icons.phone_android),
                _buildLockedField('Battle Arena UID', user?.uid ?? 'BA-000000', Icons.fingerprint),
                _buildLockedField('My Referral Code', referralCode, Icons.card_giftcard),
                const SizedBox(height: 14),
                Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(10)), child: const Row(children: [Icon(Icons.lock, size: 18, color: AppColors.gold), SizedBox(width: 8), Expanded(child: Text('Profile details are permanently verified & locked to prevent multi-accounting. Contact support to update.', style: TextStyle(color: AppColors.textMuted, fontSize: 11, height: 1.3)))])),
                const SizedBox(height: 24),
                Align(alignment: Alignment.centerLeft, child: Text('CAREER HIGHLIGHTS', style: GoogleFonts.orbitron(fontSize: 14, fontWeight: FontWeight.bold))),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _buildMiniStat(totalMatches.toString(), 'Matches Played', AppColors.cyan)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildMiniStat(totalWins.toString(), 'Wins', AppColors.gold)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildMiniStat('$winRate%', 'Win Rate', AppColors.green)),
                ]),
                const SizedBox(height: 10),
                _buildMiniStat(totalWonCoins.toStringAsFixed(0), 'Total Coins Earned', AppColors.gold),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLockedField(String label, String value, IconData icon) {
    return Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)), child: Row(children: [Icon(icon, size: 20, color: AppColors.textMuted), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)), const SizedBox(height: 2), Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary))])), const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted)]));
  }

  Widget _buildMiniStat(String val, String label, Color c) {
    return Expanded(child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)), child: Column(children: [Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: c)), const SizedBox(height: 2), Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary))])));
  }
}

class MyMatchesScreen extends StatelessWidget {
  const MyMatchesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Login Required')));
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('MY MATCHES', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface, bottom: const TabBar(indicatorColor: AppColors.cyan, labelColor: AppColors.cyan, unselectedLabelColor: AppColors.textSecondary, tabs: [Tab(text: 'UPCOMING'), Tab(text: 'LIVE'), Tab(text: 'HISTORY')])),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, userSnap) {
            List<String> joinedIds = [];
            if (userSnap.hasData && userSnap.data!.exists) { joinedIds = List<String>.from((userSnap.data!.data() as Map)['joinedMatches'] ?? []); }
            if (joinedIds.isEmpty) return const Center(child: Text('No matches joined yet.', style: TextStyle(color: AppColors.textSecondary)));

            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('matches').snapshots(),
              builder: (context, matchSnap) {
                final Map<String, Map<String, dynamic>> fsMatches = {};
                if (matchSnap.hasData) { 
                  for (var doc in matchSnap.data!.docs) { 
                    fsMatches[doc.id] = doc.data() as Map<String, dynamic>; 
                  } 
                }
                
                final myMatches = <TournamentMatch>[];
                for(var id in joinedIds) {
                  if(fsMatches.containsKey(id)) {
                    final data = fsMatches[id]!;
                    final mData = kGameModes.firstWhere((g) => g.title == data['mode'], orElse: () => kGameModes.first);
                    
                    // 🔥 Yahan isDeleted filter nahi lagaya taaki result tab se match delete na ho
                    myMatches.add(TournamentMatch(
                      id: id, title: data['title'] ?? '', mode: data['mode'] ?? '', map: data['map'] ?? '', version: 'FF MAX', banner: data['banner'] ?? mData.banner, 
                      prizePool: (data['prizePool'] as num?)?.toInt() ?? 0, perKill: (data['perKill'] as num?)?.toInt() ?? 0, entryFee: (data['entryFee'] as num?)?.toInt() ?? 0, 
                      totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 48, filledSlots: (data['filledSlots'] as num?)?.toInt() ?? 0, matchTime: data['matchTime'] ?? '',
                      scheduledAt: data['scheduledAt'] is Timestamp ? (data['scheduledAt'] as Timestamp).toDate() : null,
                      status: data['status'] ?? 'UPCOMING', roomId: data['roomId'] ?? 'TBD', roomPassword: data['roomPassword'] ?? 'TBD', rejectReason: data['cancelReason'], resultTime: data['resultTime'], resultNote: data['resultNote']
                    ));
                  }
                }

                final historyMatches = myMatches
                    .where((m) => m.status == 'RESULTED' || m.status == 'CANCELLED')
                    .toList()
                  ..sort((a, b) {
                    final aTime = _matchScheduleDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
                    final bTime = _matchScheduleDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
                    return bTime.compareTo(aTime);
                  });

                return TabBarView(children: [
                  _buildMatchList(myMatches.where((m) => m.status == 'UPCOMING').toList(), 'No upcoming matches.'),
                  _buildMatchList(myMatches.where((m) => m.status == 'ONGOING').toList(), 'No live matches currently.'),
                  _buildMatchHistory(context, historyMatches),
                ]);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildMatchList(List<TournamentMatch> matches, String emptyMsg) {
    if (matches.isEmpty) return Center(child: Text(emptyMsg, style: const TextStyle(color: AppColors.textSecondary)));
    return ListView.builder(padding: const EdgeInsets.all(16), itemCount: matches.length, itemBuilder: (ctx, i) => TournamentMatchCard(match: matches[i]));
  }

  Widget _buildMatchHistory(BuildContext context, List<TournamentMatch> matches) {
    if (matches.isEmpty) return const Center(child: Text('No match history available.', style: TextStyle(color: AppColors.textSecondary)));
    return ListView.builder(padding: const EdgeInsets.all(16), itemCount: matches.length, itemBuilder: (ctx, i) => _MatchHistoryCard(match: matches[i], index: i + 1));
  }
}

class _MatchHistoryCard extends StatelessWidget {
  final TournamentMatch match;
  final int index;
  const _MatchHistoryCard({required this.match, required this.index});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('match_roster').where('matchId', isEqualTo: match.id).snapshots(),
      builder: (context, snap) {
        bool isWin = false; int kills = 0; int rank = 0; double prizeWon = 0;
        final expectedPlayerKey = user == null ? '' : sha256.convert(utf8.encode('${match.id}|${user.uid}')).toString();
        if (snap.hasData) {
          final ownRows = snap.data!.docs.where((d) => ((d.data() as Map<String, dynamic>)['playerKey'] ?? '') == expectedPlayerKey);
          if (ownRows.isNotEmpty) {
            final data = ownRows.first.data() as Map<String, dynamic>;
            isWin = data['result'] == 'WIN'; kills = (data['kills'] as num?)?.toInt() ?? 0; rank = (data['rank'] as num?)?.toInt() ?? 0; prizeWon = (data['prizeWon'] as num?)?.toDouble() ?? 0;
          }
        }

        return InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MatchResultDetailScreen(match: match))),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: const BorderRadius.vertical(top: Radius.circular(12))), child: Row(children: [Text('$index', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMuted)), const SizedBox(width: 12), Expanded(child: Text(match.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.cyan))), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: match.status == 'CANCELLED' ? AppColors.orange.withOpacity(0.2) : (isWin ? AppColors.green.withOpacity(0.2) : AppColors.red.withOpacity(0.2)), borderRadius: BorderRadius.circular(4)), child: Text(match.status == 'CANCELLED' ? 'CANCELLED' : (isWin ? 'WIN' : 'LOSS'), style: TextStyle(color: match.status == 'CANCELLED' ? AppColors.orange : (isWin ? AppColors.green : AppColors.red), fontWeight: FontWeight.bold, fontSize: 10)))])),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(match.status == 'RESULTED' ? (match.resultTime ?? match.matchTime) : match.matchTime, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)), const SizedBox(height: 4), Row(children: [const Icon(Icons.gps_fixed, size: 12, color: AppColors.textMuted), const SizedBox(width: 4), Text('${kills > 0 ? kills : "-"} Kills', style: const TextStyle(fontSize: 11, color: AppColors.gold)), const SizedBox(width: 12), const Icon(Icons.emoji_events, size: 12, color: AppColors.textMuted), const SizedBox(width: 4), Text('Rank ${rank > 0 ? rank : "-"}', style: const TextStyle(fontSize: 11, color: AppColors.cyan))])]),
                    Row(children: [Column(children: [const Text('Paid', style: TextStyle(fontSize: 10, color: AppColors.textMuted)), Text('${match.entryFee} C', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary))]), const SizedBox(width: 20), Column(children: [const Text('Won', style: TextStyle(fontSize: 10, color: AppColors.textMuted)), Text('${prizeWon > 0 ? prizeWon.toStringAsFixed(0) : 0} ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isWin ? AppColors.green : AppColors.textSecondary))])]),
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class MatchResultDetailScreen extends StatelessWidget {
  final TournamentMatch match;
  const MatchResultDetailScreen({super.key, required this.match});
  
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    
    if (match.status == 'CANCELLED') {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('MATCH CANCELLED', style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: AppColors.surface,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.asset(
                    match.banner,
                    fit: BoxFit.cover,
                    frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(color: AppColors.surfaceLight),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                match.title,
                textAlign: TextAlign.center,
                style: GoogleFonts.orbitron(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.gold),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMatchStat('Prize Pool', '${match.prizePool} ', AppColors.gold),
                    _buildMatchStat('Entry Fee', match.entryFee == 0 ? 'FREE' : '${match.entryFee} ', AppColors.green),
                    _buildMatchStat('Per Kill', '${match.perKill} ', AppColors.cyan),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.orange.withOpacity(0.7))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('RESULT NOTE', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                    const SizedBox(height: 8),
                    Text(match.rejectReason?.trim().isNotEmpty == true ? match.rejectReason! : 'No cancellation reason was provided.', style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                decoration: BoxDecoration(color: AppColors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.red, width: 2)),
                child: const Text(
                  'MATCH CANCELLED AND REFUNDED ALL PARTICIPANTS',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.red, fontSize: 16, fontWeight: FontWeight.w900, height: 1.35),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Best of Luck for next Match..',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('MATCH RESULT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface, elevation: 0),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('match_roster').where('matchId', isEqualTo: match.id).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: PremiumLoadingView(compact: true));
          
          final allEntries = snap.data!.docs.map((d) => d.data()).toList();
          if (allEntries.isEmpty) return const Center(child: Text('Result data not found.', style: TextStyle(color: AppColors.textSecondary)));

          final expectedPlayerKey = user == null ? '' : sha256.convert(utf8.encode('${match.id}|${user.uid}')).toString();
          final myEntry = allEntries.firstWhere((e) => e['playerKey'] == expectedPlayerKey, orElse: () => {});
          final bool isWin = myEntry['result'] == 'WIN'; final int myKills = (myEntry['kills'] as num?)?.toInt() ?? 0; final int myRank = (myEntry['rank'] as num?)?.toInt() ?? 0; final double myPrize = (myEntry['prizeWon'] as num?)?.toDouble() ?? 0.0;

          allEntries.sort((a, b) {
            final rA = (a['rank'] as num?)?.toInt() ?? 999; final rB = (b['rank'] as num?)?.toInt() ?? 999;
            if (rA != rB) return rA.compareTo(rB);
            final kA = (a['kills'] as num?)?.toInt() ?? 0; final kB = (b['kills'] as num?)?.toInt() ?? 0;
            return kB.compareTo(kA);
          });

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. MATCH DETAILS CARD
                Container(
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cardBorder)),
                  child: Column(
                    children: [
                      // 🔥 Banner Fix (16/9 size)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Image.asset(
                            match.banner,
                            fit: BoxFit.cover,
                            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return const PremiumShimmer();
        },
            errorBuilder: (_, __, ___) => Container(color: AppColors.surfaceLight),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Text(match.title, textAlign: TextAlign.center, style: GoogleFonts.orbitron(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.gold)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.cardBorder)),
                              child: Text(match.resultTime != null ? 'Result on: ${match.resultTime}' : 'Organized on ${match.matchTime}', style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _buildMatchStat('Prize Pool', '${match.prizePool} ', AppColors.gold),
                                _buildMatchStat('Per Kill', '${match.perKill} ', AppColors.cyan),
                                _buildMatchStat('Entry Fee', match.entryFee == 0 ? 'FREE' : '${match.entryFee} ', AppColors.green),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 2. USER'S PERSONAL RESULT HIGHLIGHT
                if (myEntry.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: isWin ? [AppColors.green.withOpacity(0.2), AppColors.surface] : [AppColors.red.withOpacity(0.2), AppColors.surface]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isWin ? AppColors.green : AppColors.red),
                    ),
                    child: Column(
                      children: [
                        Text(isWin ? 'BOOYAH! YOU WON 🏆' : 'BETTER LUCK NEXT TIME 💔', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isWin ? AppColors.green : AppColors.red, letterSpacing: 1)),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildUserStat('YOUR RANK', myRank > 0 ? '#$myRank' : '-', AppColors.gold),
                            _buildUserStat('KILLS', myKills.toString(), AppColors.cyan),
                            _buildUserStat('PRIZE', '${myPrize.toStringAsFixed(0)} C', AppColors.green),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // 3. ADMIN RESULT NOTE
                if (match.resultNote?.trim().isNotEmpty == true) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.gold.withOpacity(0.6))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('RESULT NOTE', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      const SizedBox(height: 8),
                      Text(match.resultNote!, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, height: 1.45)),
                    ]),
                  ),
                  const SizedBox(height: 16),
                ],

                // 4. REST RESULT TABLE (GameX Style)
                Container(
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        decoration: const BoxDecoration(color: Color(0xFF1E3A8A), borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
                        child: const Row(
                          children: [
                            SizedBox(width: 30, child: Text('#', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
                            Expanded(flex: 3, child: Text('PLAYER NAME', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
                            Expanded(flex: 1, child: Text('KILLS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
                            Expanded(flex: 1, child: Text('PRIZE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.right)),
                          ],
                        ),
                      ),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: allEntries.length,
                        itemBuilder: (context, index) {
                          final player = allEntries[index];
                          final pRank = (player['rank'] as num?)?.toInt() ?? 0;
                          final pKills = (player['kills'] as num?)?.toInt() ?? 0;
                          final pPrize = (player['prizeWon'] as num?)?.toDouble() ?? 0.0;
                          final isMe = player['userId'] == user?.uid;
                          final pUid = player['gameUid'] ?? '---';
                          final pIgn = player['ign'] ?? 'Unknown';

                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                            decoration: BoxDecoration(
                              color: isMe ? AppColors.cyan.withOpacity(0.1) : (index % 2 == 0 ? AppColors.surface : AppColors.surfaceLight.withOpacity(0.3)),
                              border: const Border(bottom: BorderSide(color: AppColors.cardBorder, width: 0.5)),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 30,
                                  child: Text(
                                    '$pRank',
                                    style: TextStyle(color: pRank == 1 ? AppColors.gold : (isMe ? AppColors.cyan : AppColors.textPrimary), fontWeight: FontWeight.bold, fontSize: 13),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              pIgn,
                                              style: TextStyle(color: isMe ? AppColors.cyan : AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isMe)
                                            Container(
                                              margin: const EdgeInsets.only(left: 4),
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                              decoration: BoxDecoration(color: AppColors.cyan, borderRadius: BorderRadius.circular(4)),
                                              child: const Text('YOU', style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.w900)),
                                            ),
                                        ],
                                      ),
                                      Text('UID: $pUid', style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    '$pKills',
                                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    pPrize > 0 ? '${pPrize.toStringAsFixed(0)}' : '0',
                                    style: TextStyle(color: pPrize > 0 ? AppColors.green : AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 13),
                                    textAlign: TextAlign.right,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMatchStat(String title, String val, Color c) {
    return Column(
      children: [
        Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(val, style: TextStyle(color: c, fontSize: 16, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _buildUserStat(String title, String value, Color color) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}

class TransactionStatementScreen extends StatefulWidget {
  const TransactionStatementScreen({super.key});
  @override
  State<TransactionStatementScreen> createState() => _TransactionStatementScreenState();
}

class _TransactionStatementScreenState extends State<TransactionStatementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  @override
  void initState() { super.initState(); _tabController = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tabController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('TRANSACTION STATEMENT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface, bottom: TabBar(controller: _tabController, indicatorColor: AppColors.cyan, labelColor: AppColors.cyan, unselectedLabelColor: AppColors.textSecondary, tabs: const [Tab(text: 'DEPOSITS'), Tab(text: 'WITHDRAWALS')])),
      body: TabBarView(controller: _tabController, children: [_buildList(user, 'deposit_requests', 'DEP'), _buildList(user, 'withdrawals', 'WTH')]),
    );
  }

  Widget _buildList(User? user, String collection, String prefix) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection(collection).where('userId', isEqualTo: user?.uid).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: PremiumLoadingView(compact: true));
        final docs = snapshot.data!.docs.toList();
        docs.sort((a, b) { Timestamp t1 = (a.data() as Map)['timestamp'] ?? (a.data() as Map)['createdAt'] ?? Timestamp.now(); Timestamp t2 = (b.data() as Map)['timestamp'] ?? (b.data() as Map)['createdAt'] ?? Timestamp.now(); return t2.compareTo(t1); });
        if (docs.isEmpty) return const Center(child: Text('No transactions found.', style: TextStyle(color: AppColors.textSecondary)));
        
        return ListView.builder(
          padding: const EdgeInsets.all(16), itemCount: docs.length,
          itemBuilder: (ctx, i) {
            final d = docs[i].data() as Map<String, dynamic>;
            final status = (d['status'] ?? 'PENDING').toString().toUpperCase();
            final amount = (d['amount'] as num?)?.toDouble() ?? 0.0;
            final txnId = '$prefix-${docs[i].id.substring(0, 6).toUpperCase()}';
            final rejectReason = d['rejectReason'] as String?;

            return Container(
              margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(txnId, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.cyan, fontSize: 12)), const SizedBox(height: 4), Text(collection == 'deposit_requests' ? 'Deposit' : 'Withdrawal', style: const TextStyle(fontWeight: FontWeight.bold)), Text('${amount.toStringAsFixed(0)} Coins', style: const TextStyle(fontSize: 16, color: AppColors.gold, fontWeight: FontWeight.w900))]),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: status == 'APPROVED' || status == 'COMPLETED' ? AppColors.green : (status == 'REJECTED' ? AppColors.red : AppColors.orange), borderRadius: BorderRadius.circular(20)), child: Text(status == 'APPROVED' || status == 'COMPLETED' ? 'SUCCESS' : status, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
                  ]),
                  if (status == 'REJECTED' && rejectReason != null && rejectReason.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 10), child: Container(width: double.infinity, padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.red.withOpacity(0.3))), child: Text('Reason: $rejectReason', style: const TextStyle(color: AppColors.red, fontSize: 11, fontStyle: FontStyle.italic)))),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class IssueReportScreen extends StatefulWidget {
  const IssueReportScreen({super.key});
  @override
  State<IssueReportScreen> createState() => _IssueReportScreenState();
}

class _IssueReportScreenState extends State<IssueReportScreen> {
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _selectedCategory = 'Payment Issue';
  bool _isSubmitting = false;
  final List<String> _categories = ['Payment Issue', 'Withdrawal Issue', 'Match/Game Issue', 'Technical Bug', 'Account Issue', 'Other'];

  Future<void> _submitTicket() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (_subjectCtrl.text.isEmpty || _descCtrl.text.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all fields'))); return; }
    setState(() => _isSubmitting = true);
    try {
      final ticketId = 'BA-TKT-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
      await FirebaseFirestore.instance.collection('support_tickets').doc(ticketId).set({'ticketId': ticketId, 'userId': user.uid, 'userEmail': user.email, 'category': _selectedCategory, 'subject': _subjectCtrl.text.trim(), 'description': _descCtrl.text.trim(), 'status': 'Submitted', 'createdAt': FieldValue.serverTimestamp(), 'adminRemark': ''});
      _subjectCtrl.clear(); _descCtrl.clear();
      if (mounted) showCustomDialog(context: context, title: 'TICKET SUBMITTED 🎟️', message: 'Your support ticket $ticketId has been submitted successfully.', icon: Icons.support_agent, color: AppColors.green);
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'))); } finally { if (mounted) setState(() => _isSubmitting = false); }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('ISSUE REPORT & SUPPORT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Submit a New Ticket', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.cyan)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(value: _selectedCategory, decoration: InputDecoration(labelText: 'Issue Category', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (val) => setState(() => _selectedCategory = val!)),
            const SizedBox(height: 12),
            TextField(controller: _subjectCtrl, decoration: InputDecoration(labelText: 'Subject', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 12),
            TextField(controller: _descCtrl, maxLines: 4, decoration: InputDecoration(labelText: 'Describe your problem', filled: true, fillColor: AppColors.surfaceLight, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: 16),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.cyan, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: _isSubmitting ? null : _submitTicket, child: _isSubmitting ? const SizedBox(width: 92, height: 5, child: PremiumShimmer(borderRadius: BorderRadius.all(Radius.circular(8)))) : const Text('SUBMIT TICKET', style: TextStyle(fontWeight: FontWeight.w900))),
            const SizedBox(height: 30),
            const Text('My Submitted Tickets', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.gold)),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('support_tickets').where('userId', isEqualTo: user?.uid).snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox();
                if (snapshot.data!.docs.isEmpty) return const Text('No tickets submitted yet.', style: TextStyle(color: AppColors.textSecondary));
                final docs = snapshot.data!.docs.toList();
                docs.sort((a, b) { Timestamp t1 = (a.data() as Map)['createdAt'] ?? Timestamp.now(); Timestamp t2 = (b.data() as Map)['createdAt'] ?? Timestamp.now(); return t2.compareTo(t1); });
                
                return Column(
                  children: docs.map((doc) {
                    final d = doc.data() as Map<String, dynamic>; final status = d['status'] ?? 'Submitted'; Color statusColor = status == 'Resolved' ? AppColors.green : (status == 'Rejected' ? AppColors.red : AppColors.orange);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.cardBorder)),
                      child: ExpansionTile(
                        title: Text(d['subject'] ?? '', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)), subtitle: Text('Ticket: ${d['ticketId']}', style: const TextStyle(fontSize: 11, color: AppColors.cyan)), trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: statusColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)), child: Text(status, style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold))),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Description:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)), Text(d['description'] ?? '', style: const TextStyle(fontSize: 13)),
                              if (d['adminRemark'] != null && d['adminRemark'].toString().isNotEmpty) ...[
                                const SizedBox(height: 12), Container(padding: const EdgeInsets.all(10), width: double.infinity, decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.green.withOpacity(0.5))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Admin Reply:', style: TextStyle(fontSize: 11, color: AppColors.green, fontWeight: FontWeight.bold)), Text(d['adminRemark'], style: const TextStyle(fontSize: 12))])),
                              ],
                            ]),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('GAME STATISTICS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: StreamBuilder<DocumentSnapshot>(
        stream: user == null ? null : FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          int matches = 0; int wins = 0; int kills = 0; double wonPrize = 0.0;
          if (snapshot.hasData && snapshot.data!.exists) { final data = snapshot.data!.data() as Map<String, dynamic>; matches = ((data['totalMatchesPlayed'] ?? data['totalMatches'] ?? 0) as num).toInt(); wins = ((data['totalWins'] ?? 0) as num).toInt(); kills = ((data['totalKills'] ?? 0) as num).toInt(); wonPrize = ((data['totalWonCoins'] ?? 0) as num).toDouble(); }
          final avgKills = matches > 0 ? (kills / matches).toStringAsFixed(2) : '0.00';
          final winRate = matches > 0 ? ((wins / matches) * 100).toStringAsFixed(1) : '0.0';
          
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)]), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.cyan.withOpacity(0.4))),
                  child: Column(children: [
                    const Text('TOTAL PRIZE WON', style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.bold)), const SizedBox(height: 6), Text('${wonPrize.toStringAsFixed(2)} Coins', style: GoogleFonts.orbitron(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.gold)), const SizedBox(height: 14),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [_buildHeaderCol('Matches', matches.toString()), _buildHeaderCol('Victories', wins.toString()), _buildHeaderCol('Total Kills', kills.toString())]),
                  ]),
                ),
                const SizedBox(height: 20),
                _buildStatCard('Total Matches Played', matches.toString(), Icons.gamepad, AppColors.cyan),
                _buildStatCard('Match Wins (Booyah)', wins.toString(), Icons.emoji_events, AppColors.gold),
                _buildStatCard('Total Eliminations (Kills)', kills.toString(), Icons.whatshot, AppColors.red),
                _buildStatCard('Average Kills / Match', avgKills, Icons.gps_fixed, AppColors.green),
                _buildStatCard('Win Rate Ratio', '$winRate%', Icons.pie_chart, AppColors.cyan),
                _buildStatCard('Favorite Mode', 'Clash Squad 2v2', Icons.shield, AppColors.gold),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeaderCol(String label, String val) { return Column(children: [Text(val, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.cyan)), Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))]); }

  Widget _buildStatCard(String label, String val, IconData icon, Color c) {
    return Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Row(children: [Icon(icon, color: c, size: 20), const SizedBox(width: 12), Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold))]), Text(val, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: c))]));
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const int _pageSize = 10;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> _docs = [];
  final Set<String> _readIds = {};
  QueryDocumentSnapshot<Map<String, dynamic>>? _lastDocument;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _readSubscription;
  bool _loading = false;
  bool _hasMore = true;
  bool _profileReady = false;
  DateTime _accountCreatedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Object? _error;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _readSubscription = FirebaseFirestore.instance.collection('notification_reads')
          .where('userId', isEqualTo: user.uid)
          .orderBy('readAt', descending: true)
          .limit(1000)
          .snapshots()
          .listen((snapshot) {
        if (!mounted) return;
        setState(() {
          _readIds
            ..clear()
            ..addAll(snapshot.docs.map((doc) => (doc.data()['notificationId'] ?? '').toString()));
        });
      }, onError: (error) {
        debugPrint('Notification read markers failed: $error');
      });
      _loadAccountCreatedAt(user.uid);
    }
  }

  @override
  void dispose() {
    _readSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadAccountCreatedAt(String uid) async {
    try {
      final profile = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final value = profile.data()?['createdAt'];
      if (value is Timestamp) {
        _accountCreatedAt = value.toDate();
      } else if (value is DateTime) {
        _accountCreatedAt = value;
      }
      if (!mounted) return;
      setState(() => _profileReady = true);
      await _loadNextPage();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _profileReady = true;
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _loadNextPage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !_profileReady || _loading || !_hasMore) return;
    setState(() { _loading = true; _error = null; });
    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection('notifications')
          .where('userId', whereIn: [user.uid, 'ALL'])
          .where('createdAt', isGreaterThanOrEqualTo: _accountCreatedAt)
          .orderBy('createdAt', descending: true)
          .limit(_pageSize);
      if (_lastDocument != null) query = query.startAfterDocument(_lastDocument!);
      final page = await query.get();
      if (!mounted) return;
      setState(() {
        _docs.addAll(page.docs);
        if (page.docs.isNotEmpty) _lastDocument = page.docs.last;
        _hasMore = page.docs.length == _pageSize;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error; _loading = false; });
    }
  }

  Future<void> _markRead(String notificationId) async {
    if (_readIds.contains(notificationId)) return;
    try {
      await SecureBackend.instance.markNotificationRead(notificationId);
      if (mounted) setState(() => _readIds.add(notificationId));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update notification: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: Text('Please sign in to view notifications.', style: TextStyle(color: AppColors.textSecondary))),
      );
    }
    if (_docs.isEmpty && _loading) {
      return const Scaffold(backgroundColor: AppColors.background, body: Center(child: PremiumLoadingView(compact: true)));
    }
    if (_docs.isEmpty && _error != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('NOTIFICATIONS'), backgroundColor: AppColors.surface),
        body: Center(child: Text('Notifications could not be loaded: $_error', textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary))),
      );
    }
    if (_docs.isEmpty && !_hasMore) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('NOTIFICATIONS'), backgroundColor: AppColors.surface),
        body: const Center(child: Text('No notifications yet.', style: TextStyle(color: AppColors.textSecondary))),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('NOTIFICATIONS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        backgroundColor: AppColors.surface,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: Text('${_readIds.length} READ', style: const TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold))),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _docs.length + (_hasMore || _loading || _error != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _docs.length) {
            if (_error != null) return TextButton(onPressed: _loadNextPage, child: const Text('RETRY LOADING NOTIFICATIONS'));
            if (_loading) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
            return Center(child: TextButton.icon(
              onPressed: _loadNextPage,
              icon: const Icon(Icons.expand_more),
              label: const Text('LOAD MORE NOTIFICATIONS'),
            ));
          }
          final doc = _docs[index];
          final data = doc.data();
          final isRead = _readIds.contains(doc.id);
          final catColor = data['color'] == 'gold'
              ? AppColors.gold
              : (data['color'] == 'green' ? AppColors.green : (data['color'] == 'red' ? AppColors.red : AppColors.cyan));
          final createdAt = data['createdAt'];
          final time = createdAt is Timestamp ? createdAt.toDate() : null;
          final category = (data['cat'] ?? 'SYSTEM').toString();
          final title = (data['title'] ?? '').toString();
          final description = (data['desc'] ?? '').toString();

          return InkWell(
            onTap: () => _markRead(doc.id),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isRead ? AppColors.cardBorder : catColor.withOpacity(0.65)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Row(children: [
                      if (!isRead) Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 6),
                        decoration: const BoxDecoration(color: AppColors.cyan, shape: BoxShape.circle)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: catColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                        child: Text(category, style: TextStyle(color: catColor, fontWeight: FontWeight.w900, fontSize: 10)),
                      ),
                    ]),
                    Text(time != null ? '${time.day}/${time.month}/${time.year}  ${time.hour}:${time.minute.toString().padLeft(2, '0')}' : 'Just now',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
                  ]),
                  const SizedBox(height: 8),
                  Text(title, style: TextStyle(fontWeight: isRead ? FontWeight.w600 : FontWeight.w900, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(description, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 6),
                  Text(isRead ? 'READ' : 'TAP TO MARK AS READ',
                    style: TextStyle(color: isRead ? AppColors.textMuted : AppColors.cyan, fontSize: 9, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class NoticeScreen extends StatelessWidget {
  const NoticeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final rules = [
      {'title': '⚠️ HACKERS & POV RULES UPDATE ⚠️', 'desc': 'har player ko apna POV / Screen Recording match ke baad kam se kam 24 HOURS tak rakhna zaruri hai.\n\nmanagement aapse 24 hours ke andar kabhi bhi POV Ban karke maang sakte hain, isliye usse delete karna allowed nahi hoga agar us match ka pov nhi hua toh ban.\n\nKabhi-kabhi host turant POV nahi maangte, lekin phir bhi aapko apni recording 24 hours tak safe rakhni hogi.\n\nAgar kisi player ko DEVICE CHECK ke liye bulaya jata hai, toh usse SAME PHONE me aana hoga jisme usne match khela tha.'},
      {'title': '✅ Rules for Safe Environment', 'desc': 'Replay mobile me available hona chahiye.\nSirf Free Fire MAX se khelna h free fire normal allowed nahi hoga.\n\nJo bhi player hacks ya unfair files use karte hue pakda gaya, usse DIRECT BAN kiya jayega. No Unban Chance.\n\nAgar kisi normal match me aapse 2 baar POV manga ja chuka hai, toh 3rd baar POV maangne par agar aap provide nahi karte ho, toh DIRECT BAN hoga.\n\nPOV sirf proper SCREEN RECORDING hona chahiye, replay not allow.\n\nPrize tabhi milega jab aap clip aur POV me FAIR gameplay dikhaoge. Otherwise – NO PRIZE.'},
      {'title': '📌 IMPORTANT RULES', 'desc': 'Every Player Of FreeFire Game Name (Not User) Per Day Match Join Limit Is 10 in LW/CS ONLY (Whether You Play Or Match is Cancel Doesn\'t Matter). IF YOU EXCEED IT THEN ₹50 PENALTY + Every Extra 5 Match Again -50 Penalty.\n\nAND RECORDING IS MANDATORY FOR EVIDENCE PURPOSE, ATLEAST YOU SHOULD HAVE RECORDING OF LAST 24 HOURS.\n\nAND IF SOMEONE PLAYED WITH SAME GAME ID WITH MULTIPLE ACCOUNT THEN THAT ACCOUNT WILL BE BANNED ... WITHOUT ANY WARNING!! ⚠️\n\nRegistering with Multiple Names while Joining like user1/user2 will NOT be accepted. Random / Random By not accepted. ONLY 1 NAME AT A TIME. PENALTY = 50'},
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('NOTICE & RULES', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
            child: const Row(children: [Icon(Icons.warning, color: AppColors.red, size: 28), SizedBox(width: 12), Expanded(child: Text('OFFICIAL BATTLE ARENA ANTI-CHEAT & ESPORTS CODE OF CONDUCT', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5)))]),
          ),
          const SizedBox(height: 16),
          ...rules.map((r) => Container(
            margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r['title']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.cyan)), const SizedBox(height: 8), Text(r['desc']!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.5))]),
          )),
        ],
      ),
    );
  }
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final terms = [
      {'icon': Icons.person, 'color': Colors.blue, 'title': 'Eligibility (18+ Age Requirement)', 'rule': 'Rule #1', 'desc': 'By registering on and using this platform, you confirm that you are at least 18 years of age. Participation in any match, contest, or paid activity is strictly restricted to users who meet this minimum age requirement. The platform reserves the right to suspend or terminate accounts found to be in violation of this condition without prior notice.'},
      {'icon': Icons.block, 'color': Colors.red, 'title': 'No Cancellation After Entry', 'rule': 'Rule #2', 'desc': 'User can not cancel their entry once joined any paid match.'},
      {'icon': Icons.access_time, 'color': Colors.orange, 'title': 'Late Entry Policy', 'rule': 'Rule #3', 'desc': 'If you are failed to enter the match before the given match start time, then you will not be eligible for a refund.'},
      {'icon': Icons.gavel, 'color': Colors.purple, 'title': 'Anti-Cheat Policy', 'rule': 'Rule #4', 'desc': 'If you are found using any kind of hack or team up technique then your account will be blocked and you will not get any kind of withdrawal or refund.'},
      {'icon': Icons.warning, 'color': Colors.amber, 'title': 'Multiple Account Policy', 'rule': 'Rule #5', 'desc': 'Using multiple IDs on our app is prohibited. If found using multiple IDs then we will ban your ID from our app.'},
      {'icon': Icons.currency_exchange, 'color': Colors.green, 'title': 'Match Cancellation & Refund Policy', 'rule': 'Rule #6', 'desc': 'If any match is cancelled due to any reason from our side, then users will get their match fee refunded in their account.'},
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Terms & Conditions', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: AppColors.surface),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Please read these terms carefully before participating', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 16),
          ...terms.map((t) => Container(
            margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: (t['color'] as Color).withOpacity(0.2), child: Icon(t['icon'] as IconData, color: t['color'] as Color)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), Text(t['rule'] as String, style: const TextStyle(color: AppColors.textMuted, fontSize: 11))])),
                  ]),
                ),
                const Divider(color: AppColors.cardBorder, height: 1),
                Padding(padding: const EdgeInsets.all(16), child: Text(t['desc'] as String, style: const TextStyle(color: AppColors.textSecondary, fontSize: 15, height: 1.7))),
              ],
            ),
          )),
          Container(
            padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF1E1B4B), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.blueAccent)),
            child: Column(children: [const Icon(Icons.info, color: Colors.blueAccent, size: 28), const SizedBox(height: 8), const Text('📋 Important Notice', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 8), const Text('By participating in any match or contest on our platform, you agree to abide by these terms and conditions. Violation of any of these rules may result in account suspension or permanent ban.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.65))]),
          ),
          const SizedBox(height: 30),
          const Center(child: Text('Last updated: 11/11/2026', style: TextStyle(color: AppColors.textMuted, fontSize: 11))),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final policies = <Map<String, dynamic>>[
      {'title': 'Match Cancellation Policy', 'desc': 'Battle Arena reserves the right to cancel any match at any time without any reason.', 'isRed': false},
      {'title': 'Age Requirement', 'desc': 'By participating in Battle Arena Matches, you accept and agree that you are above 18 years in age.', 'isRed': false},
      {'title': 'Suspicious Activity', 'desc': 'In case the investigators or spectators find any suspicious player in the gameplay, Battle Arena reserves the right to disqualify, suspend or put the doer\'s account on hold and also cancel their Prize prizes or amount.', 'isRed': false},
      {'title': 'Multiple Account Policy', 'desc': 'IF WE FOUND USING MULTIPLE ID THEN YOU WILL BE BANNED FROM OUR APP', 'isRed': true},
      {'title': 'Technical Issues', 'desc': 'In case of any technical glitch, the match may get cancelled and in such cases the entry fees will be refunded to the participants or re-match may take place.\n\nIn case any player fails to submit correct details while participating in any match then the reward/prize amount will be cancelled for that player and no refund will be processed.', 'isRed': false},
      {'title': 'Prohibited Activities', 'desc': 'Players are not allowed to use any Mod or Hack in the Gameplay. If anyone is found suspicious, immediate action will be taken, the account will be suspended, all the pending withdrawals will be cancelled and wallet balance will become useless.\n\nMis-using any in-game glitches or errors will result in disqualification of that player from the match and no reward for the same match will be considered.', 'isRed': false},
      {'title': 'Emulator Usage', 'desc': 'Do not use any Emulator to Play in non-emulator matches. Such players will be kicked and if remains un-kicked then they may not get the match rewards/prizes.', 'isRed': false},
      {'title': 'Match Participation Guidelines', 'desc': '• Participants need to make sure to grab Match Details such as Room ID and Password before the match start time. The Room Id and Password are shared in the app and also through SMS. Grab them and join the room quickly. In case the participants fail to join the room before the match start time, they won\'t be able to join the match later on and no refund will be processed for the same.\n\n• In case participants fail to join the room due to any external issues from participants end (incl. Slow internet, multi-tasking, minimizing game, Receiving Calls or SMS, etc.) then no refund will be processed.\n\n• If the participants are kicked or auto-kicked from the room without any reasons then the refund will be issued upon submitting proper valid evidences such as a Screenshot of the Error Screen or Message.\n\n• Any of the policies mentioned here can change, get updates or removed at any time, so keep checking here for the latest policies and rules.', 'isRed': false},
      {'title': 'Fair Play Policy', 'desc': 'Before participating in any match at Battle Arena, you agree to the Fair Play Policy and accept it.', 'isRed': false},
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: AppColors.surface),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: policies.map((p) {
          final bool isRed = p['isRed'] as bool? ?? false;
          return Container(
            margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
            child: Column(children: [Text(p['title'] as String, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), const SizedBox(height: 8), Container(width: 40, height: 3, color: AppColors.red), const SizedBox(height: 12), Text(p['desc'] as String, textAlign: TextAlign.center, style: TextStyle(color: isRed ? AppColors.red : AppColors.textSecondary, fontSize: 13, height: 1.5, fontWeight: isRed ? FontWeight.bold : FontWeight.normal))]),
          );
        }).toList(),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('About Us', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: AppColors.surface),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE53935), Color(0xFFF4511E)]), borderRadius: BorderRadius.circular(12)), child: Column(children: [Text('Welcome to Battle Arena', style: GoogleFonts.orbitron(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)), const SizedBox(height: 8), const Text('Your Premier Free Fire Esports Platform', style: TextStyle(color: Colors.white, fontSize: 13))])),
          const SizedBox(height: 16),
          _buildAboutCard(Icons.bolt, Colors.red, 'Premier Esports Platform', 'Battle Arena is a premier esports platform dedicated to Free Fire tournaments, bringing competitive gaming and exciting rewards to players across the community.'),
          _buildAboutCard(Icons.groups, Colors.orange, 'For All Skill Levels', 'Join Battle Arena to compete in professionally organized Free Fire tournaments and earn real rewards based on your in-game performance. Whether you\'re a casual player or a competitive gamer, our platform offers tournaments for all skill levels.'),
          _buildAboutCard(Icons.monetization_on, Colors.amber, 'Daily Tournaments & Rewards', 'Transform your passion for Free Fire into rewards and recognition. Battle Arena hosts daily tournaments where you can compete against other skilled players, showcase your abilities, and climb the leaderboards to win amazing prizes.'),
          _buildAboutCard(Icons.verified, Colors.green, 'Fair & Secure', 'Participate in custom room tournaments, earn rewards for each kill, and compete for victory royales. With secure registration, fair gameplay monitoring, and instant prize distribution, Battle Arena provides the ultimate Free Fire esports experience.'),
          const SizedBox(height: 16),
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE53935), Color(0xFFF4511E)]), borderRadius: BorderRadius.circular(12)), child: const Text('Ready to compete? Join tournaments and start Prize today! 🏆', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
        ],
      ),
    );
  }
  Widget _buildAboutCard(IconData icon, Color color, String title, String desc) { return Container(margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(8)), child: Icon(icon, color: color, size: 24)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)), const SizedBox(height: 6), Text(desc, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.5))]))])); }
}

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final faqs = [
      {'icon': Icons.emoji_events, 'color': Colors.amber, 'title': 'Why didn\'t I receive my prizes?', 'tag': 'Prizes', 'tagColor': Colors.green, 'ans': 'If you didn\'t receive your prize, it might be due to pending verification. Please ensure you submitted valid POV/screen recording. Contact support if the issue persists.'},
      {'icon': Icons.gamepad, 'color': Colors.blue, 'title': 'When Should I Start Recording?', 'tag': 'Gameplay', 'tagColor': Colors.blue, 'ans': 'You must start recording from the lobby/spawn island until the match ends (Booyah or elimination).'},
      {'icon': Icons.shuffle, 'color': Colors.purple, 'title': 'Can I know the custom room settings of matches?', 'tag': 'Matches', 'tagColor': Colors.purple, 'ans': 'Custom room settings vary by match mode. You can check the "Match Rules" section on the match details page.'},
      {'icon': Icons.monetization_on, 'color': Colors.amber, 'title': 'How can I earn and use bonus Coins?', 'tag': 'Coins', 'tagColor': Colors.amber, 'ans': 'You can earn bonus Coins through referrals, special events, and daily rewards. They can be used to join matches or withdraw as per rules.'},
      {'icon': Icons.shuffle, 'color': Colors.purple, 'title': 'Can I know when matches are added?', 'tag': 'Matches', 'tagColor': Colors.purple, 'ans': 'Matches are usually added 24 hours in advance. Keep an eye on the Upcoming tab or turn on notifications.'},
      {'icon': Icons.sos, 'color': Colors.red, 'title': 'What should I do if my prizes are not credited to my account within the given time?', 'tag': 'Support', 'tagColor': Colors.red, 'ans': 'Please raise a support ticket from the app menu. Our team will resolve it within 24 hours.'},
      {'icon': Icons.monetization_on, 'color': Colors.amber, 'title': 'When will I receive my purchased Coins?', 'tag': 'Coins', 'tagColor': Colors.amber, 'ans': 'Coins are credited within 10-15 minutes after admin verifies your UTR and payment screenshot.'},
      {'icon': Icons.shuffle, 'color': Colors.purple, 'title': 'How do I join a match?', 'tag': 'Matches', 'tagColor': Colors.purple, 'ans': 'Go to Home, select a match, click Join, select an empty slot, enter your IGN & UID, and pay the entry fee.'},
      {'icon': Icons.monetization_on, 'color': Colors.amber, 'title': 'How do I withdraw my earnings?', 'tag': 'Coins', 'tagColor': Colors.amber, 'ans': 'Go to Wallet -> Withdraw Coins. Enter your UPI ID and amount (Min 11, Max 1000). It will be processed within 2-4 hours.'},
      {'icon': Icons.person_outline, 'color': Colors.teal, 'title': 'How can I update my profile details?', 'tag': 'Account', 'tagColor': Colors.teal, 'ans': 'Open My Profile from the app menu. Review the available profile fields and save any changes shown there. If a detail cannot be edited, contact support with your registered account information.'},
      {'icon': Icons.lock_outline, 'color': Colors.blueGrey, 'title': 'What should I do if I forget my password?', 'tag': 'Account', 'tagColor': Colors.blueGrey, 'ans': 'On the login screen, choose Forgot Password and enter your registered email address. Follow the password reset link sent to your inbox.'},
      {'icon': Icons.notifications_active_outlined, 'color': Colors.deepPurple, 'title': 'How do I receive match and result alerts?', 'tag': 'Notifications', 'tagColor': Colors.deepPurple, 'ans': 'Allow Battle Arena notifications in your phone settings and keep notifications enabled inside the app, where available. Check the Notifications screen for in-app updates.'},
      {'icon': Icons.receipt_long, 'color': Colors.cyan, 'title': 'Where can I check my deposit or withdrawal status?', 'tag': 'Coins', 'tagColor': Colors.cyan, 'ans': 'Open Wallet and view the transaction history or statement section. A transaction may show a pending, processing, approved, or completed status.'},
      {'icon': Icons.confirmation_number_outlined, 'color': Colors.orange, 'title': 'How can I report a match or payment issue?', 'tag': 'Support', 'tagColor': Colors.orange, 'ans': 'Open Issue & Support Tickets, submit the issue with accurate details, and keep the ticket ID so you can refer to the same request later.'},
      {'icon': Icons.videogame_asset_outlined, 'color': Colors.pink, 'title': 'Where can I find my previous match results?', 'tag': 'Matches', 'tagColor': Colors.pink, 'ans': 'Open My Matches and check the Resulted section. Select a completed match to view the result details available for that match.'},
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Frequently Asked Questions', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: AppColors.surface),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _buildFilterChip('All', true), const SizedBox(width: 8),
              _buildFilterChip('🏆 Prizes', false), const SizedBox(width: 8),
              _buildFilterChip('🎮 Gameplay', false), const SizedBox(width: 8),
              _buildFilterChip('💰 Coins', false), const SizedBox(width: 8),
              _buildFilterChip('⚔️ Matches', false), const SizedBox(width: 8),
              _buildFilterChip('🆘 Support', false),
            ]),
          ),
          const SizedBox(height: 20),
          ...faqs.map((f) => Container(
            margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)),
            child: Theme(data: ThemeData().copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
              leading: Icon(f['icon'] as IconData, color: f['color'] as Color, size: 28),
              title: Text(f['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Container(margin: const EdgeInsets.only(top: 6), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: (f['tagColor'] as Color).withOpacity(0.2), borderRadius: BorderRadius.circular(12)), child: Text(f['tag'] as String, style: TextStyle(color: f['tagColor'] as Color, fontSize: 10, fontWeight: FontWeight.bold))),
              children: [Padding(padding: const EdgeInsets.all(16), child: Text(f['ans'] as String, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.65)))],
            )),
          )),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)]), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Still need help?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 8),
              const Text('If you couldn\'t find the answer you\'re looking for, our support team is here to help!', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 16),
              ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), onPressed: () => openExternalUrl(context, AppConfig.telegramUrl), child: const Text('Contact Support', style: TextStyle(fontWeight: FontWeight.bold))),
            ]),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(color: isSelected ? AppColors.cyan : AppColors.surfaceLight, borderRadius: BorderRadius.circular(20)), child: Text(label, style: TextStyle(color: isSelected ? Colors.black : AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 12)));
  }
}

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  Widget _buildSocialCard({required BuildContext context, required String title, required String subtitle, required String link, required Color color, required IconData icon, required String actionLabel}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.5)), boxShadow: [BoxShadow(color: color.withOpacity(0.12), blurRadius: 12, spreadRadius: 1)]),
      child: Material(color: Colors.transparent, child: InkWell(
        borderRadius: BorderRadius.circular(14), onTap: () => openExternalUrl(context, link),
        child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color)), child: Center(child: Icon(icon, color: color, size: 26))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.textPrimary)), const SizedBox(height: 3), Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)), const SizedBox(height: 4), Text(link, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis)])),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)), child: Text(actionLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11))),
        ])),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('OFFICIAL COMMUNITY & SUPPORT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)), backgroundColor: AppColors.surface),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF0F172A)]), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cyan.withOpacity(0.6))), child: Row(children: [buildAppLogo(size: 56, radius: 14), const SizedBox(width: 14), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('BATTLE ARENA OFFICIAL', style: TextStyle(fontFamily: 'Orbitron', fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.cyan)), SizedBox(height: 4), Text('Connect on all official platforms for room schedules, stream highlights & 24/7 helpdesk.', style: TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.3))]))])),
            const SizedBox(height: 18),
            Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.cardBorder)), child: Row(children: [const Icon(Icons.email, color: AppColors.cyan, size: 24), const SizedBox(width: 12), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Official Support Email:', style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold)), SizedBox(height: 2), Text(AppConfig.supportEmail, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.cyan))])), IconButton(icon: const Icon(Icons.copy, color: AppColors.cyan, size: 20), onPressed: () { Clipboard.setData(const ClipboardData(text: AppConfig.supportEmail)); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Support email copied!'))); })])),
            const SizedBox(height: 20),
            Row(children: [Container(width: 4, height: 16, color: AppColors.gold), const SizedBox(width: 8), const Text('OFFICIAL SOCIAL MEDIA HUBS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1))]),
            const SizedBox(height: 12),
            _buildSocialCard(context: context, title: 'YouTube Channel', subtitle: 'Daily Tournament Livestreams & Top Highlights', link: AppConfig.youtubeUrl, color: const Color(0xFFFF0000), icon: Icons.play_circle_fill, actionLabel: 'SUBSCRIBE'),
            _buildSocialCard(context: context, title: 'Telegram Channel', subtitle: 'Room IDs, Match Alerts & Instant Notices', link: AppConfig.telegramUrl, color: const Color(0xFF0088CC), icon: Icons.send_rounded, actionLabel: 'JOIN NOW'),
            _buildSocialCard(context: context, title: 'Instagram Handle', subtitle: 'Winner Showcases, Clips & Esports Community', link: AppConfig.instagramUrl, color: const Color(0xFFE1306C), icon: Icons.camera_alt, actionLabel: 'FOLLOW'),
            _buildSocialCard(context: context, title: 'Discord Server', subtitle: 'Voice Scrim Rooms, Clan LFG & Support Tickets', link: AppConfig.discordUrl, color: const Color(0xFF5865F2), icon: Icons.forum, actionLabel: 'CONNECT'),
            _buildSocialCard(context: context, title: 'WhatsApp Official Channel', subtitle: 'Latest Announcements & Community Hub', link: AppConfig.whatsappChannelUrl, color: const Color(0xFF25D366), icon: Icons.chat, actionLabel: 'JOIN CHANNEL'),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
