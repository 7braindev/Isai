// listen_together_service.dart
// Full Dart parity of ListenTogetherManager.kt
// Real-time multi-device synchronized audio playback rooms (Party Mode / Room) powered by Firebase RTDB

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/connect_models.dart';
import '../models/models.dart';
import '../catalogs/catalog_resolver.dart';

class ListenTogetherService {
  static const String _rtdbUrl = 'https://isai-49b51-default-rtdb.firebaseio.com';
  static ListenTogetherService? _instance;

  static ListenTogetherService get instance {
    _instance ??= ListenTogetherService._();
    return _instance!;
  }

  ListenTogetherService._();

  late final FirebaseDatabase _database;
  SharedPreferences? _prefs;

  String _deviceId = '';
  String _deviceName = 'Flutter Device';
  int _serverTimeOffset = 0;

  StreamSubscription<DatabaseEvent>? _roomSubscription;
  StreamSubscription<DatabaseEvent>? _connectedSubscription;
  Timer? _driftTimer;
  Timer? _heartbeatTimer;

  int _lastProcessedVersion = 0;
  int _lastHostVersion = 0;
  bool _isInitialized = false;

  // State Notifiers / Callbacks
  final ValueNotifier<RoomData?> currentRoom = ValueNotifier(null);
  final ValueNotifier<RoomSyncStatus> syncStatus = ValueNotifier(RoomSyncStatus.disconnected);
  final ValueNotifier<String?> errorMessage = ValueNotifier(null);

  // External player interaction hooks (wired by PlayerNotifier / Riverpod)
  void Function(Song song, double positionSec, bool shouldPlay)? onGuestPlaySongRequested;
  void Function(bool shouldPlay)? onGuestPlayStateChanged;
  void Function(double positionSec)? onGuestSeekRequested;
  void Function(int volumePercent)? onGuestVolumeChanged;
  double Function()? onGetCurrentPositionSec;
  Song? Function()? onGetCurrentSong;
  bool Function()? onGetIsPlaying;

  String get deviceId => _deviceId;
  String get deviceName => _deviceName;
  bool get isInRoom => currentRoom.value != null;
  bool get isHost => currentRoom.value?.hostDeviceId == _deviceId;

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

    // Check hardware signature to guarantee physical uniqueness even across device backups
    String hwSignature = '';
    if (!kIsWeb) {
      try {
        final devInfo = DeviceInfoPlugin();
        if (Platform.isAndroid) {
          final a = await devInfo.androidInfo;
          hwSignature = '${a.brand}_${a.model}_${a.id}_${a.device}';
        } else if (Platform.isIOS) {
          final i = await devInfo.iosInfo;
          hwSignature = i.identifierForVendor ?? 'ios';
        }
      } catch (_) {}
    }

    final savedHw = _prefs?.getString('isai_room_hw_signature') ?? '';
    _deviceId = _prefs?.getString('isai_room_device_id') ?? '';

    if (_deviceId.isEmpty || (hwSignature.isNotEmpty && savedHw != hwSignature)) {
      final rand = Random().nextInt(999999).toString().padLeft(6, '0');
      final prefix = kIsWeb ? 'web' : (Platform.isAndroid ? 'android' : 'ios');
      _deviceId = '${prefix}_${hwSignature.hashCode.abs()}_${DateTime.now().millisecondsSinceEpoch}_$rand';
      await _prefs?.setString('isai_room_device_id', _deviceId);
      if (hwSignature.isNotEmpty) {
        await _prefs?.setString('isai_room_hw_signature', hwSignature);
      }
    }

    await _resolveDeviceName();
    await _initClockOffset();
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

  Future<void> _initClockOffset() async {
    try {
      _database.ref('.info/serverTimeOffset').onValue.listen((event) {
        final val = event.snapshot.value;
        if (val is num) {
          _serverTimeOffset = val.toInt();
        }
      });
      final snap = await _database.ref('.info/serverTimeOffset').get().timeout(const Duration(milliseconds: 600));
      if (snap.exists && snap.value is num) {
        _serverTimeOffset = (snap.value as num).toInt();
      }
    } catch (e) {
      debugPrint('[ListenTogether] Error reading serverTimeOffset: $e');
    }
  }

  int get estimatedServerTime => DateTime.now().millisecondsSinceEpoch + _serverTimeOffset;

  /// Returns the host's exact expected position right now in real time
  double getExpectedHostPosition() {
    final room = currentRoom.value;
    if (room == null) return 0.0;
    final ps = room.playbackState;
    if (ps.state != 'PLAYING') return ps.positionSec;

    final now = estimatedServerTime;
    final latencySec = max(0.0, (now - ps.serverTimestamp) / 1000.0);
    return ps.positionSec + latencySec;
  }

  String _generateRoomCode() {
    const chars = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    final rand = Random();
    final code = List.generate(4, (_) => chars[rand.nextInt(chars.length)]).join();
    return 'ISAI-$code';
  }

  // ── Create Room ──────────────────────────────────────────────────────────

  Future<RoomData> createRoom({Song? initialSong, double currentPos = 0.0, int volume = 100}) async {
    await init();
    if (isInRoom) {
      await leaveRoom();
    }

    errorMessage.value = null;
    final roomCode = _generateRoomCode();
    final roomId = roomCode;
    final now = estimatedServerTime;
    _lastHostVersion = 1;

    // Check if initialSong has audioUrl; if missing, resolve from local catalogs
    Song? resolvedSong = initialSong;
    if (resolvedSong != null && (resolvedSong.audioUrl == null || resolvedSong.audioUrl!.isEmpty)) {
      final cached = CatalogResolver.findSongInAllCatalogs(resolvedSong.videoId, title: resolvedSong.title);
      if (cached?.audioUrl != null && cached!.audioUrl!.isNotEmpty) {
        resolvedSong = resolvedSong.copyWith(audioUrl: cached.audioUrl);
      }
    }

    final songPayload = resolvedSong != null ? RoomSong.fromSong(resolvedSong) : null;
    final bool isPlayingInitial = resolvedSong != null && (onGetIsPlaying?.call() ?? true);

    final initialPlayback = RoomPlaybackState(
      state: isPlayingInitial ? 'PLAYING' : (resolvedSong != null ? 'PAUSED' : 'IDLE'),
      positionSec: currentPos,
      serverTimestamp: now,
      version: 1,
      song: songPayload,
      action: resolvedSong != null ? 'PLAY' : 'INIT',
      volume: volume,
    );

    final myDevice = RoomDevice(
      deviceId: _deviceId,
      deviceName: _deviceName,
      deviceType: kIsWeb ? 'WEB' : (Platform.isAndroid ? 'ANDROID' : 'IOS'),
      isHost: true,
      connected: true,
      joinedAt: now,
      lastSeenAt: now,
    );

    final roomData = RoomData(
      roomId: roomId,
      roomCode: roomCode,
      hostDeviceId: _deviceId,
      hostDeviceName: _deviceName,
      createdAt: now,
      updatedAt: now,
      version: 1,
      playbackState: initialPlayback,
      devices: {_deviceId: myDevice},
    );

    try {
      await _database.ref('rooms/$roomId').set(roomData.toJson());
      _attachToRoom(roomId);
      currentRoom.value = roomData;
      syncStatus.value = RoomSyncStatus.synced;
      return roomData;
    } catch (e) {
      errorMessage.value = 'Failed to create room: $e';
      rethrow;
    }
  }

  // ── Join Room ────────────────────────────────────────────────────────────

  Future<RoomData> joinRoom(String codeOrId) async {
    await init();
    var clean = codeOrId.trim().toUpperCase();
    if (!clean.startsWith('ISAI-')) {
      clean = 'ISAI-$clean';
    }
    final roomId = clean;

    if (currentRoom.value?.roomId == roomId) {
      return currentRoom.value!;
    }

    if (isInRoom) {
      await leaveRoom();
    }

    errorMessage.value = null;

    try {
      final snap = await _database.ref('rooms/$roomId').get();
      if (!snap.exists || snap.value == null) {
        throw Exception('Room $roomId not found! Please check the code.');
      }

      final rawData = snap.value as Map<dynamic, dynamic>;
      final roomData = RoomData.fromJson(rawData);

      // If local deviceId collided with hostDeviceId (e.g. Android backup restore),
      // regenerate a guaranteed unique deviceId immediately so guest is never treated as host!
      if (roomData.hostDeviceId == _deviceId) {
        final rand = Random().nextInt(999999).toString().padLeft(6, '0');
        _deviceId = 'guest_${DateTime.now().millisecondsSinceEpoch}_$rand';
        await _prefs?.setString('isai_room_device_id', _deviceId);
        debugPrint('[ListenTogether] DeviceId collided with Host! Regenerated new guest deviceId: $_deviceId');
      }

      // Max 3 devices constraint
      final isAlreadyMember = roomData.devices.containsKey(_deviceId);
      if (!isAlreadyMember && roomData.connectedCount >= 3) {
        throw Exception('Room is full (Maximum 3 devices allowed)');
      }

      final now = estimatedServerTime;
      final myDevice = RoomDevice(
        deviceId: _deviceId,
        deviceName: _deviceName,
        deviceType: kIsWeb ? 'WEB' : (Platform.isAndroid ? 'ANDROID' : 'IOS'),
        isHost: false, // Joining an existing room makes this device a guest
        connected: true,
        joinedAt: isAlreadyMember ? (roomData.devices[_deviceId]?.joinedAt ?? now) : now,
        lastSeenAt: now,
      );

      await _database.ref('rooms/$roomId/devices/$_deviceId').set(myDevice.toJson());

      _attachToRoom(roomId);
      currentRoom.value = roomData;
      syncStatus.value = RoomSyncStatus.synced;

      // Immediately synchronize guest player to host playback state
      _handleGuestSync(roomData.playbackState, force: true);

      return roomData;
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    }
  }

  // ── Attach & Listen to Room ──────────────────────────────────────────────

  void _attachToRoom(String roomId) {
    _cleanupListeners();
    _lastProcessedVersion = 0;
    syncStatus.value = RoomSyncStatus.syncing;

    final roomRef = _database.ref('rooms/$roomId');

    // On disconnect, mark offline
    roomRef.child('devices/$_deviceId').onDisconnect().update({
      'connected': false,
      'lastSeenAt': ServerValue.timestamp,
    });

    // Connection listener
    _connectedSubscription = _database.ref('.info/connected').onValue.listen((event) {
      final connected = event.snapshot.value == true;
      if (connected) {
        syncStatus.value = RoomSyncStatus.synced;
        roomRef.child('devices/$_deviceId').update({
          'connected': true,
          'lastSeenAt': estimatedServerTime,
        });
      } else {
        syncStatus.value = RoomSyncStatus.reconnecting;
      }
    });

    // Heartbeat every 10 seconds
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (isInRoom) {
        roomRef.child('devices/$_deviceId/lastSeenAt').set(estimatedServerTime);
      }
    });

    // Main room data listener
    _roomSubscription = roomRef.onValue.listen((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) {
        // Room was closed / deleted by host
        _handleRoomDeleted();
        return;
      }

      final rawData = event.snapshot.value as Map<dynamic, dynamic>;
      final updatedRoom = RoomData.fromJson(rawData);
      currentRoom.value = updatedRoom;

      // If we are a GUEST, process host playback state
      if (updatedRoom.hostDeviceId != _deviceId) {
        _handleGuestSync(updatedRoom.playbackState);
      }
    });

    // Drift recovery loop (every 1.0s for guests for tight synchronization)
    _driftTimer = Timer.periodic(const Duration(milliseconds: 1000), (_) {
      if (isInRoom && !isHost) {
        _performDriftCheck();
      }
    });
  }

  int _getNextVersion(int roomVersion) {
    _lastHostVersion = max(_lastHostVersion, roomVersion) + 1;
    return _lastHostVersion;
  }

  void _handleGuestSync(RoomPlaybackState newState, {bool force = false}) {
    final currentSong = onGetCurrentSong?.call();
    final bool isPlayingLocally = onGetIsPlaying?.call() ?? false;
    final roomSong = newState.song;

    final isDifferentSong = roomSong != null &&
        (currentSong == null || currentSong.videoId != roomSong.videoId);

    // If host is playing but guest is not playing locally, or it's a different song, guest needs to load and play
    final bool needsPlaybackStart = roomSong != null && (isDifferentSong || (newState.isPlaying && !isPlayingLocally));

    if (!force && !needsPlaybackStart && newState.version <= _lastProcessedVersion) {
      return;
    }
    _lastProcessedVersion = max(_lastProcessedVersion, newState.version);

    final now = estimatedServerTime;
    final latencySec = newState.state == 'PLAYING'
        ? max(0.0, (now - newState.serverTimestamp) / 1000.0)
        : 0.0;
    final expectedPos = newState.positionSec + latencySec;

    debugPrint('[ListenTogether] _handleGuestSync: song=${roomSong?.title}, hostState=${newState.state}, isPlayingLocally=$isPlayingLocally, needsPlaybackStart=$needsPlaybackStart, force=$force');

    if (roomSong != null) {
      if (needsPlaybackStart) {
        onGuestPlaySongRequested?.call(
          roomSong.toSong(),
          expectedPos,
          newState.isPlaying,
        );
      } else {
        // Same song and already playing/loaded, synchronize playback state & seek
        if (newState.isPlaying) {
          onGuestPlayStateChanged?.call(true);
          if (onGetCurrentPositionSec != null) {
            final cur = onGetCurrentPositionSec!();
            if ((cur - expectedPos).abs() > 0.20) {
              onGuestSeekRequested?.call(expectedPos);
            }
          }
        } else {
          onGuestPlayStateChanged?.call(false);
          onGuestSeekRequested?.call(newState.positionSec);
        }
      }
    } else {
      if (newState.state == 'PAUSED') {
        onGuestPlayStateChanged?.call(false);
      }
    }

    if (newState.volume >= 0 && newState.volume <= 100) {
      onGuestVolumeChanged?.call(newState.volume);
    }
  }

  void _performDriftCheck() {
    final room = currentRoom.value;
    if (room == null || onGetCurrentPositionSec == null) return;

    final ps = room.playbackState;
    if (ps.state != 'PLAYING') return;

    final isPlayingLocally = onGetIsPlaying?.call() ?? false;
    final roomSong = ps.song;
    final currentSong = onGetCurrentSong?.call();

    // If host is playing, but guest isn't playing or song changed, resync immediately!
    if (!isPlayingLocally || (roomSong != null && (currentSong == null || currentSong.videoId != roomSong.videoId))) {
      debugPrint('[ListenTogether] Drift check: Guest not playing or out of sync. Forcing guest sync...');
      _handleGuestSync(ps, force: true);
      return;
    }

    final now = estimatedServerTime;
    final latencySec = max(0.0, (now - ps.serverTimestamp) / 1000.0);
    final expectedPos = ps.positionSec + latencySec;
    final actualPos = onGetCurrentPositionSec!();

    final drift = (actualPos - expectedPos).abs();
    // High-precision sync: any drift > 200ms (0.2s) is immediately corrected!
    if (drift > 0.20) {
      debugPrint('[ListenTogether] Drift detected (${(drift * 1000).round()}ms). Resyncing guest to ${expectedPos.toStringAsFixed(2)}s');
      onGuestSeekRequested?.call(expectedPos);
    }
  }

  // ── Host Controls ────────────────────────────────────────────────────────

  Future<void> hostPlay(double currentPos) async {
    if (!isInRoom || !isHost) return;
    final room = currentRoom.value!;
    final now = estimatedServerTime;
    final newVersion = _getNextVersion(room.version);

    final newState = room.playbackState.copyWith(
      state: 'PLAYING',
      positionSec: currentPos,
      serverTimestamp: now,
      version: newVersion,
      action: 'PLAY',
    );

    await _database.ref('rooms/${room.roomId}').update({
      'version': newVersion,
      'updatedAt': now,
      'playbackState': newState.toJson(),
    });
  }

  Future<void> hostPause(double currentPos) async {
    if (!isInRoom || !isHost) return;
    final room = currentRoom.value!;
    final now = estimatedServerTime;
    final newVersion = _getNextVersion(room.version);

    final newState = room.playbackState.copyWith(
      state: 'PAUSED',
      positionSec: currentPos,
      serverTimestamp: now,
      version: newVersion,
      action: 'PAUSE',
    );

    await _database.ref('rooms/${room.roomId}').update({
      'version': newVersion,
      'updatedAt': now,
      'playbackState': newState.toJson(),
    });
  }

  Future<void> hostSeek(double targetPos) async {
    if (!isInRoom || !isHost) return;
    final room = currentRoom.value!;
    final now = estimatedServerTime;
    final newVersion = _getNextVersion(room.version);

    final newState = room.playbackState.copyWith(
      positionSec: targetPos,
      serverTimestamp: now,
      version: newVersion,
      action: 'SEEK',
    );

    await _database.ref('rooms/${room.roomId}').update({
      'version': newVersion,
      'updatedAt': now,
      'playbackState': newState.toJson(),
    });
  }

  Future<void> hostChangeSong(Song song, double startPos) async {
    if (!isInRoom || !isHost) return;
    final room = currentRoom.value!;
    final now = estimatedServerTime;
    final newVersion = _getNextVersion(room.version);

    // Make sure audioUrl is resolved if possible
    Song effective = song;
    if (effective.audioUrl == null || effective.audioUrl!.isEmpty) {
      final cached = CatalogResolver.findSongInAllCatalogs(effective.videoId, title: effective.title);
      if (cached?.audioUrl != null && cached!.audioUrl!.isNotEmpty) {
        effective = effective.copyWith(audioUrl: cached.audioUrl);
      }
    }

    final newState = RoomPlaybackState(
      state: 'PLAYING',
      positionSec: startPos,
      serverTimestamp: now,
      version: newVersion,
      song: RoomSong.fromSong(effective),
      action: 'PLAY_SONG',
      volume: room.playbackState.volume,
    );

    await _database.ref('rooms/${room.roomId}').update({
      'version': newVersion,
      'updatedAt': now,
      'playbackState': newState.toJson(),
    });
  }


  Future<void> hostSetVolume(int volumePercent) async {
    if (!isInRoom || !isHost) return;
    final room = currentRoom.value!;
    final now = estimatedServerTime;
    final newVersion = _getNextVersion(room.version);

    final newState = room.playbackState.copyWith(
      volume: volumePercent,
      version: newVersion,
      action: 'VOLUME',
    );

    await _database.ref('rooms/${room.roomId}').update({
      'version': newVersion,
      'updatedAt': now,
      'playbackState': newState.toJson(),
    });
  }

  // ── Leave Room ───────────────────────────────────────────────────────────

  Future<void> leaveRoom() async {
    final room = currentRoom.value;
    if (room == null) return;

    try {
      final roomRef = _database.ref('rooms/${room.roomId}');
      if (isHost) {
        // If host leaves and only 1 device was connected, remove room
        if (room.connectedCount <= 1) {
          await roomRef.remove();
        } else {
          // Transfer host or mark offline
          await roomRef.child('devices/$_deviceId').update({'connected': false});
        }
      } else {
        await roomRef.child('devices/$_deviceId').update({'connected': false});
      }
    } catch (e) {
      debugPrint('[ListenTogether] Error leaving room: $e');
    } finally {
      _cleanupListeners();
      currentRoom.value = null;
      syncStatus.value = RoomSyncStatus.disconnected;
    }
  }

  void _handleRoomDeleted() {
    _cleanupListeners();
    currentRoom.value = null;
    syncStatus.value = RoomSyncStatus.disconnected;
    errorMessage.value = 'The party room was closed by the host.';
  }

  void _cleanupListeners() {
    _roomSubscription?.cancel();
    _roomSubscription = null;
    _connectedSubscription?.cancel();
    _connectedSubscription = null;
    _driftTimer?.cancel();
    _driftTimer = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }
}

extension RoomPlaybackStateExtension on RoomPlaybackState {
  RoomPlaybackState copyWith({
    String? state,
    double? positionSec,
    int? serverTimestamp,
    int? version,
    RoomSong? song,
    String? action,
    int? volume,
  }) =>
      RoomPlaybackState(
        state: state ?? this.state,
        positionSec: positionSec ?? this.positionSec,
        serverTimestamp: serverTimestamp ?? this.serverTimestamp,
        version: version ?? this.version,
        song: song ?? this.song,
        action: action ?? this.action,
        volume: volume ?? this.volume,
      );
}
