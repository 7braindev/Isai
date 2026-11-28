// permission_service.dart
// Unified permission management for ISAI Music
// Handles Android 13+ (POST_NOTIFICATIONS, READ_MEDIA_AUDIO) and Android <=12 (READ_EXTERNAL_STORAGE)

import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

class PermissionService {
  PermissionService._();

  /// Requests all necessary application permissions (Notifications, Audio/Storage)
  /// Identical to the logic in android-app MainActivity.kt
  static Future<void> requestAllAppPermissions() async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      final permissionsToRequest = <ph.Permission>[];

      // 1. Notification Permission (Android 13+ / Tiramisu, API 33+)
      if (sdkInt >= 33) {
        final notifStatus = await ph.Permission.notification.status;
        if (!notifStatus.isGranted) {
          permissionsToRequest.add(ph.Permission.notification);
        }

        // 2. Audio Permission (Android 13+)
        final audioStatus = await ph.Permission.audio.status;
        if (!audioStatus.isGranted) {
          permissionsToRequest.add(ph.Permission.audio);
        }
      } else {
        // Android 12 and below: READ_EXTERNAL_STORAGE
        final storageStatus = await ph.Permission.storage.status;
        if (!storageStatus.isGranted) {
          permissionsToRequest.add(ph.Permission.storage);
        }
      }

      if (permissionsToRequest.isNotEmpty) {
        debugPrint('[PermissionService] Requesting permissions: $permissionsToRequest');
        await permissionsToRequest.request();
      }
    } catch (e) {
      debugPrint('[PermissionService] Error requesting permissions: $e');
    }
  }

  /// Checks and requests media audio / storage permissions specifically for local songs
  static Future<bool> requestMediaPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      if (sdkInt >= 33) {
        var status = await ph.Permission.audio.status;
        if (!status.isGranted) {
          status = await ph.Permission.audio.request();
        }
        return status.isGranted;
      } else {
        var status = await ph.Permission.storage.status;
        if (!status.isGranted) {
          status = await ph.Permission.storage.request();
        }
        return status.isGranted;
      }
    } catch (e) {
      debugPrint('[PermissionService] Error requesting media permission: $e');
      return false;
    }
  }

  /// Checks if media permission is currently granted
  static Future<bool> isMediaPermissionGranted() async {
    if (kIsWeb || !Platform.isAndroid) return true;

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.version.sdkInt >= 33) {
        return await ph.Permission.audio.isGranted;
      } else {
        return await ph.Permission.storage.isGranted;
      }
    } catch (e) {
      return false;
    }
  }

  /// Open device app settings if permanently denied
  static Future<bool> openSettings() async {
    return await ph.openAppSettings();
  }
}
