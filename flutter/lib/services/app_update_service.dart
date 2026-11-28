// app_update_service.dart
// In-App Update Service for ISAI Flutter
// Parity with android-app AppUpdateService.kt

import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_update_model.dart';
import '../models/models.dart';
import '../widgets/update_dialog.dart';

class AppUpdateService {
  AppUpdateService._();
  static final AppUpdateService instance = AppUpdateService._();

  static const MethodChannel _updaterChannel =
      MethodChannel('com.saavn.music.isai/app_updater');

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _rtdb = FirebaseDatabase.instance;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
      headers: {'User-Agent': 'ISAI-InApp-Updater-Flutter'},
    ),
  );

  bool _isChecking = false;

  /// Evaluates user eligibility based on targetMode
  bool isUserEligibleForUpdate(AppUpdateModel updateInfo, UserProfile? user) {
    final mode = updateInfo.targetMode.toUpperCase().trim();
    if (mode == 'ALL' || mode.isEmpty) {
      return true;
    }

    final userEmail = user?.email.trim().toLowerCase() ?? '';
    final userId = user?.id.trim() ?? '';
    final emails = updateInfo.targetEmails.map((e) => e.trim().toLowerCase()).toList();
    final ids = updateInfo.targetUserIds.map((e) => e.trim()).toList();

    final isDirectlyTargeted = (userEmail.isNotEmpty && emails.contains(userEmail)) ||
        (userId.isNotEmpty && ids.contains(userId));

    if (mode == 'SPECIFIC_USERS') {
      return isDirectlyTargeted;
    }

    if (mode == 'TESTERS_ONLY' || mode == 'BETA') {
      final isTesterUser =
          user?.isTester == true || (user?.updateChannel.toUpperCase() == 'BETA');
      return isTesterUser || isDirectlyTargeted;
    }

    return true;
  }

  /// Checks Firestore / RTDB for a new version
  Future<AppUpdateModel?> checkForUpdate({UserProfile? user}) async {
    if (kIsWeb) return null;
    try {
      final updateInfo = await _fetchUpdateConfig();
      if (updateInfo == null) return null;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 1;

      debugPrint(
          '🔍 AppUpdateService: Local VersionCode: $currentVersionCode, Remote: ${updateInfo.latestVersionCode}');

      if (updateInfo.latestVersionCode > currentVersionCode) {
        if (!isUserEligibleForUpdate(updateInfo, user)) {
          debugPrint(
              'ℹ️ Update v${updateInfo.latestVersionName} available, but user not eligible (${updateInfo.targetMode}).');
          return null;
        }

        final isStrictlyForced = updateInfo.isForceUpdate ||
            (currentVersionCode < updateInfo.minRequiredVersionCode);

        return updateInfo.copyWith(isForceUpdate: isStrictlyForced);
      }

      return null;
    } catch (e) {
      debugPrint('⚠️ AppUpdateService checkForUpdate error: $e');
      return null;
    }
  }

  /// Fetches update config from Firestore first, then falls back to RTDB
  Future<AppUpdateModel?> _fetchUpdateConfig() async {
    // 1. Try Firestore: app_config / version
    try {
      final doc = await _firestore.collection('app_config').doc('version').get();
      if (doc.exists && doc.data() != null) {
        return AppUpdateModel.fromJson(doc.data()!);
      }
    } catch (e) {
      debugPrint('Firestore update fetch skipped: $e');
    }

    // 2. Try Firebase RTDB SDK
    try {
      final event = await _rtdb.ref('app_config/version').get();
      if (event.exists && event.value != null) {
        final rawMap = jsonDecode(jsonEncode(event.value)) as Map<String, dynamic>;
        return AppUpdateModel.fromJson(rawMap);
      }
    } catch (e) {
      debugPrint('RTDB SDK update fetch skipped: $e');
    }

    // 3. Fallback direct HTTP fetch to Firebase RTDB endpoint
    try {
      final response = await http
          .get(
            Uri.parse(
                'https://isai-49b51-default-rtdb.firebaseio.com/app_config/version.json'),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return AppUpdateModel.fromJson(data);
      }
    } catch (e) {
      debugPrint('HTTP RTDB update fetch failed: $e');
    }

    return null;
  }

  /// Downloads the APK and triggers the Android Package Installer
  Future<void> downloadAndInstallApk({
    required AppUpdateModel updateInfo,
    required void Function(double progress, String currentMb, String totalMb)
        onProgress,
    required void Function(String message) onError,
    required VoidCallback onReadyToInstall,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      // On web or iOS, simply open the download page
      openUpdateUrl(updateInfo.downloadUrl);
      return;
    }

    String downloadUrl = updateInfo.downloadUrl.trim();
    if (downloadUrl.isEmpty ||
        downloadUrl == 'https://isaihub.web.app' ||
        downloadUrl.endsWith('/update')) {
      downloadUrl = 'https://isaihub.web.app/isai.dat';
    }

    try {
      onProgress(0.02, '0.0 MB', '...');

      final tempDir = await getTemporaryDirectory();
      final updateDir = Directory('${tempDir.path}/updates');
      if (!updateDir.existsSync()) {
        updateDir.createSync(recursive: true);
      }

      final saveFile = File('${updateDir.path}/isai_latest.apk');
      if (saveFile.existsSync()) {
        try {
          saveFile.deleteSync();
        } catch (_) {}
      }

      await _dio.download(
        downloadUrl,
        saveFile.path,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = (received / total).clamp(0.05, 0.99);
            final currentMb = '${(received / (1024 * 1024)).toStringAsFixed(1)} MB';
            final totalMb = '${(total / (1024 * 1024)).toStringAsFixed(1)} MB';
            onProgress(progress, currentMb, totalMb);
          } else {
            final currentMb = '${(received / (1024 * 1024)).toStringAsFixed(1)} MB';
            onProgress(0.5, currentMb, '...');
          }
        },
      );

      onProgress(1.0, '', '');
      onReadyToInstall();

      // Launch native Package Installer
      await installApk(saveFile.path, fallbackUrl: downloadUrl);
    } catch (e) {
      debugPrint('❌ APK Download Error: $e');
      onError(e.toString());
      // Open in browser as reliable fallback
      openUpdateUrl(downloadUrl);
    }
  }

  /// Invokes Android native install intent
  Future<void> installApk(String filePath, {String? fallbackUrl}) async {
    try {
      final result = await _updaterChannel.invokeMethod<String>('installApk', {
        'filePath': filePath,
      });

      if (result == 'PERMISSION_REQUIRED') {
        debugPrint('⚠️ Install permission required; opened Settings');
      }
    } catch (e) {
      debugPrint('⚠️ Native APK installer invocation error: $e');
      if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
        openUpdateUrl(fallbackUrl);
      }
    }
  }

  /// Fallback: opens download URL in user's browser
  Future<void> openUpdateUrl(String? rawUrl) async {
    final url = (rawUrl != null && rawUrl.isNotEmpty && rawUrl != 'https://isaihub.web.app')
        ? rawUrl
        : 'https://isaihub.web.app/update';
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Failed to open update URL: $e');
    }
  }

  /// UI Helper: Prompts update if available
  Future<void> promptUpdateIfAvailable(
    BuildContext context, {
    UserProfile? user,
    bool isManual = false,
  }) async {
    if (_isChecking) return;
    _isChecking = true;

    try {
      final update = await checkForUpdate(user: user);
      if (!context.mounted) return;

      if (update != null) {
        showDialog(
          context: context,
          barrierDismissible: !update.isForceUpdate,
          builder: (ctx) => UpdateDialog(updateInfo: update),
        );
      } else if (isManual) {
        final packageInfo = await PackageInfo.fromPlatform();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✨ You are using the latest version of ISAI Music (v${packageInfo.version})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (isManual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚠️ Could not check for updates: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      _isChecking = false;
    }
  }
}
