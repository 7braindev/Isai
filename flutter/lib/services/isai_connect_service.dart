// isai_connect_service.dart
// Full Dart parity of IsaiConnectManager.kt
// Spotify Connect-style cross-device remote control & real-time device synchronization via Firebase RTDB

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/connect_models.dart';
import '../models/models.dart';
import 'local_storage_service.dart';

class IsaiConnectService {
  static const String _rtdbUrl = 'https://isai-49b51-default-rtdb.firebaseio.com';
  static IsaiConnectService? _instance;

  static IsaiConnectService get instance {
    _instance ??= IsaiConnectService._();
    return _instance!;
  }

  IsaiConnectService._();

  late final FirebaseDatabase _database;
  SharedPreferences? _prefs;

  String _deviceId = '';
  String _deviceName = 'Flutter Device';
  String _userKey = 'guest_user';
  String _userEmail = '';
  int _lastHandledCommandTimestamp = 0;
  bool _isListening = false;

  StreamSubscription<DatabaseEvent>? _devicesSubscription;
  StreamSubscription<DatabaseEvent>? _playbackSubscription;
  StreamSubscription<DatabaseEvent>? _commandsSubscription;
  StreamSubscription<DatabaseEvent>? _connectedSubscription;
  Timer? _heartbeatTimer;
  bool _isInitialized = false;

  // Notifiers / State
  final ValueNotifier<List<ConnectDevice>> devices = ValueNotifier(const []);
  final ValueNotifier<ConnectPlaybackState?> playbackState = ValueNotifier(null);
  final ValueNotifier<bool> isMultiDeviceSeparate = ValueNotifier(false);

  // External player callbacks (wired by PlayerNotifier / Riverpod)
  void Function()? onRemotePlay;
  void Function()? onRemotePause;
  void Function()? onRemoteNext;
  void Function()? onRemotePrevious;
  void Function(Duration position)? onRemoteSeek;
  void Function(double volume)? onRemoteVolume;
  void Function(Song song, Duration startPosition)? onRemotePlaySong;

  String get deviceId => _deviceId;
  String get deviceName => _deviceName;
  String get userEmail => _userEmail;

  bool isMyDeviceActive() {
    final activeId = playbackState.value?.currentDeviceId;
    return activeId == null || activeId.isEmpty || activeId == _deviceId;
  }

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      _database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _rtdbUrl,
      );
    } catch (_) {
      _database = FirebaseDatabase.instance;
    }

    _prefs = await SharedPreferences.getInstance();
    _deviceId = _prefs?.getString('isai_connect_device_id') ?? '';
    if (_deviceId.isEmpty) {
      final rand = Random().nextInt(999999).toString().padLeft(6, '0');
      final prefix = kIsWeb ? 'web' : (Platform.isAndroid ? 'android' : 'ios');
      _deviceId = '${prefix}_connect_${DateTime.now().millisecondsSinceEpoch}_$rand';
      await _prefs?.setString('isai_connect_device_id', _deviceId);
    }

    isMultiDeviceSeparate.value = LocalStorageService.instance.isMultiDevicePlaybackSeparate();

    await _resolveDeviceName();

    // Listen to Firebase Auth state to associate with user
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && user.email != null && user.email!.isNotEmpty) {
        setUser(user.email!, user.uid);
      } else {
        final local = LocalStorageService.instance.getUserProfile();
        if (local != null && local.email.isNotEmpty) {
          setUser(local.email, local.id);
        } else {
          setUser('guest_user', 'guest_user');
        }
      }
    });
  }

  Future<void> _resolveDeviceName() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (kIsWeb) {
        final webInfo = await deviceInfo.webBrowserInfo;
        _deviceName = 'ISAI Web (${webInfo.browserName.name})';
      } else if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        final brand = android.brand.isNotEmpty
            ? '${android.brand[0].toUpperCase()}${android.brand.substring(1)}'
            : '';
        final model = android.model;
        if (model.toLowerCase().contains(brand.toLowerCase())) {
          _deviceName = model;
        } else {
          _deviceName = '$brand $model'.trim();
        }
      } else if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        _deviceName = ios.name.isNotEmpty ? ios.name : 'iPhone';
      }
    } catch (e) {
      _deviceName = kIsWeb ? 'ISAI Web' : 'ISAI Device';
    }
  }

  static String sanitizeUserId(String rawId) {
    if (rawId.isEmpty) return 'guest_user';
    return rawId.toLowerCase().trim().replaceAll(RegExp(r'[.#$\[\]]'), '_');
  }

  void setUser(String email, String uid) {
    final effective = email.isNotEmpty ? email : uid;
    final sanitized = sanitizeUserId(effective);
    if (_userKey == sanitized && _isListening) return;

    _userEmail = email;
    _userKey = sanitized;
    _lastHandledCommandTimestamp = DateTime.now().millisecondsSinceEpoch;
    _registerDevice();
    _attachListeners();
  }

  void setMultiDeviceSeparate(bool separate) {
    isMultiDeviceSeparate.value = separate;
    LocalStorageService.instance.setMultiDevicePlaybackSeparate(separate);
    _database.ref('connect/$_userKey/preferences/multiDeviceSeparate').set(separate);
  }

  // ── Device Registration & Heartbeat ──────────────────────────────────────

  void _registerDevice() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final deviceRef = _database.ref('connect/$_userKey/devices/$_deviceId');

    final info = ConnectDevice(
      deviceId: _deviceId,
      deviceName: _deviceName,
      platform: kIsWeb ? 'web' : (Platform.isAndroid ? 'android' : 'ios'),
      lastActiveAt: now,
      isActive: true,
    );

    deviceRef.set(info.toJson());
    deviceRef.onDisconnect().update({
      'isActive': false,
      'lastActiveAt': ServerValue.timestamp,
    });

    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      deviceRef.update({
        'lastActiveAt': DateTime.now().millisecondsSinceEpoch,
        'isActive': true,
      });
    });
  }

  // ── Listeners ────────────────────────────────────────────────────────────

  void _attachListeners() {
    _devicesSubscription?.cancel();
    _playbackSubscription?.cancel();
    _commandsSubscription?.cancel();
    _connectedSubscription?.cancel();
    _isListening = true;

    // 1. Devices list
    _devicesSubscription = _database.ref('connect/$_userKey/devices').onValue.listen((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) {
        devices.value = [];
        return;
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final raw = event.snapshot.value as Map<dynamic, dynamic>;
      final list = <ConnectDevice>[];
      raw.forEach((k, v) {
        if (v is Map) {
          final dev = ConnectDevice.fromJson(v);
          // Only show devices active within last 40s or this device
          final isOnline = dev.isActive && (now - dev.lastActiveAt <= 40000);
          if (dev.deviceId == _deviceId || isOnline) {
            list.add(dev);
          }
        }
      });
      // Sort: current device first, then active devices, then recent
      list.sort((a, b) {
        if (a.deviceId == _deviceId) return -1;
        if (b.deviceId == _deviceId) return 1;
        if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
        return b.lastActiveAt.compareTo(a.lastActiveAt);
      });
      devices.value = list;
    });

    // 2. Playback state
    _playbackSubscription = _database.ref('connect/$_userKey/playbackState').onValue.listen((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) {
        playbackState.value = null;
        return;
      }
      final raw = event.snapshot.value as Map<dynamic, dynamic>;
      playbackState.value = ConnectPlaybackState.fromJson(raw);
    });

    // 3. Remote commands
    _commandsSubscription = _database.ref('connect/$_userKey/command').onValue.listen((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) return;
      final raw = event.snapshot.value as Map<dynamic, dynamic>;
      final cmd = ConnectRemoteCommand.fromJson(raw);

      // Ignore old or already handled commands
      if (cmd.timestamp <= _lastHandledCommandTimestamp) return;
      _lastHandledCommandTimestamp = cmd.timestamp;

      // Ignore commands sent by our own device
      if (cmd.issuedByDeviceId == _deviceId) return;

      // Check if command is targeted to us or global
      final isTargetedToMe = cmd.targetDeviceId.isEmpty || cmd.targetDeviceId == _deviceId;
      if (!isTargetedToMe) return;

      _executeRemoteCommand(cmd);
    });
  }

  void _executeRemoteCommand(ConnectRemoteCommand cmd) {
    debugPrint('[IsaiConnect] Executing remote command: ${cmd.action} from ${cmd.issuedByDeviceId}');
    switch (cmd.action) {
      case 'PLAY':
        onRemotePlay?.call();
        break;
      case 'PAUSE':
        onRemotePause?.call();
        break;
      case 'NEXT':
        onRemoteNext?.call();
        break;
      case 'PREV':
        onRemotePrevious?.call();
        break;
      case 'SEEK':
        onRemoteSeek?.call(Duration(milliseconds: cmd.positionMs));
        break;
      case 'SET_VOLUME':
        onRemoteVolume?.call(cmd.volume);
        break;
      case 'PLAY_SONG':
        if (cmd.songId.isNotEmpty) {
          final song = Song(
            videoId: cmd.songId,
            title: cmd.songTitle,
            channelTitle: cmd.songArtist,
            thumbnailUrl: cmd.songArtwork,
            audioUrl: cmd.songAudioUrl,
          );
          onRemotePlaySong?.call(song, Duration(milliseconds: cmd.positionMs));
        }
        break;
    }
  }

  // ── Sync Playback State from Local Player ─────────────────────────────────

  void syncLocalPlayback({
    Song? song,
    bool isPlaying = false,
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
    double volume = 1.0,
    int queueIndex = 0,
  }) {
    // If separate mode is active, do not force override remote state
    if (isMultiDeviceSeparate.value) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final state = ConnectPlaybackState(
      currentDeviceId: _deviceId,
      currentSongId: song?.videoId ?? '',
      currentTitle: song?.title ?? '',
      currentArtist: song?.channelTitle ?? '',
      currentArtwork: song?.thumbnailUrl ?? '',
      currentAudioUrl: song?.audioUrl ?? '',
      durationMs: duration.inMilliseconds,
      positionMs: position.inMilliseconds,
      isPlaying: isPlaying,
      volume: volume,
      queueIndex: queueIndex,
      updatedAt: now,
      updatedByDeviceId: _deviceId,
    );

    _database.ref('connect/$_userKey/playbackState').set(state.toJson());
  }

  // ── Remote Dispatch Operations ───────────────────────────────────────────

  Future<void> sendRemoteCommand(
    String action, {
    String targetDeviceId = '',
    Song? song,
    Duration position = Duration.zero,
    double volume = 1.0,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final cmd = ConnectRemoteCommand(
      action: action,
      targetDeviceId: targetDeviceId,
      positionMs: position.inMilliseconds,
      songId: song?.videoId ?? '',
      songTitle: song?.title ?? '',
      songArtist: song?.channelTitle ?? '',
      songArtwork: song?.thumbnailUrl ?? '',
      songAudioUrl: song?.audioUrl ?? '',
      timestamp: now,
      issuedByDeviceId: _deviceId,
      volume: volume,
    );

    await _database.ref('connect/$_userKey/command').set(cmd.toJson());
  }

  /// Transfer playback to a specific device
  Future<void> transferPlaybackTo(ConnectDevice targetDevice, {Song? currentSong, Duration? pos}) async {
    // 1. Switch active player device
    await _database.ref('connect/$_userKey/playbackState/currentDeviceId').set(targetDevice.deviceId);

    // 2. Dispatch command to target device
    if (currentSong != null) {
      await sendRemoteCommand(
        'PLAY_SONG',
        targetDeviceId: targetDevice.deviceId,
        song: currentSong,
        position: pos ?? Duration.zero,
      );
    } else {
      await sendRemoteCommand(
        'PLAY',
        targetDeviceId: targetDevice.deviceId,
      );
    }

    // 3. Pause local playback if transferring away from this device
    if (targetDevice.deviceId != _deviceId) {
      onRemotePause?.call();
    }
  }
}
