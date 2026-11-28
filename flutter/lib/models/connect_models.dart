// connect_models.dart
// Models for ISAI Listen Together (Party Room) and ISAI Connect (Multi-Device Remote Control)

import 'models.dart';

// ── Room (Listen Together) Models ──────────────────────────────────────────

enum RoomSyncStatus {
  synced,
  syncing,
  reconnecting,
  disconnected,
}

class RoomDevice {
  final String deviceId;
  final String deviceName;
  final String deviceType;
  final bool isHost;
  final bool connected;
  final int joinedAt;
  final int lastSeenAt;

  const RoomDevice({
    required this.deviceId,
    required this.deviceName,
    this.deviceType = 'ANDROID',
    this.isHost = false,
    this.connected = true,
    this.joinedAt = 0,
    this.lastSeenAt = 0,
  });

  factory RoomDevice.fromJson(Map<dynamic, dynamic> json) => RoomDevice(
        deviceId: json['deviceId']?.toString() ?? '',
        deviceName: json['deviceName']?.toString() ?? 'Device',
        deviceType: json['deviceType']?.toString() ?? 'ANDROID',
        isHost: json['isHost'] == true,
        connected: json['connected'] == true,
        joinedAt: (json['joinedAt'] as num?)?.toInt() ?? 0,
        lastSeenAt: (json['lastSeenAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'deviceType': deviceType,
        'isHost': isHost,
        'connected': connected,
        'joinedAt': joinedAt,
        'lastSeenAt': lastSeenAt,
      };
}

class RoomSong {
  final String videoId;
  final String title;
  final String artist;
  final String artwork;
  final String audioUrl;
  final int durationMs;

  const RoomSong({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.artwork,
    required this.audioUrl,
    required this.durationMs,
  });

  factory RoomSong.fromSong(Song song) => RoomSong(
        videoId: song.videoId,
        title: song.title,
        artist: song.channelTitle,
        artwork: song.thumbnailUrl,
        audioUrl: song.audioUrl ?? '',
        durationMs: song.durationMs,
      );

  Song toSong() => Song(
        videoId: videoId,
        title: title,
        channelTitle: artist,
        thumbnailUrl: artwork,
        audioUrl: audioUrl,
        durationMs: durationMs,
      );

  factory RoomSong.fromJson(Map<dynamic, dynamic> json) => RoomSong(
        videoId: json['videoId']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        artist: json['artist']?.toString() ?? '',
        artwork: json['artwork']?.toString() ?? '',
        audioUrl: json['audioUrl']?.toString() ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'videoId': videoId,
        'title': title,
        'artist': artist,
        'artwork': artwork,
        'audioUrl': audioUrl,
        'durationMs': durationMs,
      };
}

class RoomPlaybackState {
  final String state; // PLAYING, PAUSED, IDLE
  final double positionSec;
  final int serverTimestamp;
  final int version;
  final RoomSong? song;
  final String action;
  final int volume;

  const RoomPlaybackState({
    this.state = 'IDLE',
    this.positionSec = 0.0,
    this.serverTimestamp = 0,
    this.version = 0,
    this.song,
    this.action = '',
    this.volume = 100,
  });

  bool get isPlaying => state == 'PLAYING';

  factory RoomPlaybackState.fromJson(Map<dynamic, dynamic> json) => RoomPlaybackState(
        state: json['state']?.toString() ?? 'IDLE',
        positionSec: (json['positionSec'] as num?)?.toDouble() ?? 0.0,
        serverTimestamp: (json['serverTimestamp'] as num?)?.toInt() ?? 0,
        version: (json['version'] as num?)?.toInt() ?? 0,
        song: json['song'] != null && json['song'] is Map
            ? RoomSong.fromJson(json['song'] as Map<dynamic, dynamic>)
            : null,
        action: json['action']?.toString() ?? '',
        volume: (json['volume'] as num?)?.toInt() ?? 100,
      );

  Map<String, dynamic> toJson() => {
        'state': state,
        'positionSec': positionSec,
        'serverTimestamp': serverTimestamp,
        'version': version,
        'song': song?.toJson(),
        'action': action,
        'volume': volume,
      };
}

class RoomData {
  final String roomId;
  final String roomCode;
  final String hostDeviceId;
  final String hostDeviceName;
  final int createdAt;
  final int updatedAt;
  final int version;
  final RoomPlaybackState playbackState;
  final Map<String, RoomDevice> devices;

  const RoomData({
    required this.roomId,
    required this.roomCode,
    required this.hostDeviceId,
    required this.hostDeviceName,
    this.createdAt = 0,
    this.updatedAt = 0,
    this.version = 1,
    this.playbackState = const RoomPlaybackState(),
    this.devices = const {},
  });

  int get connectedCount => devices.values.where((d) => d.connected).length;

  factory RoomData.fromJson(Map<dynamic, dynamic> json) {
    final devMap = <String, RoomDevice>{};
    if (json['devices'] != null && json['devices'] is Map) {
      (json['devices'] as Map).forEach((k, v) {
        if (v is Map) {
          devMap[k.toString()] = RoomDevice.fromJson(v);
        }
      });
    }

    return RoomData(
      roomId: json['roomId']?.toString() ?? '',
      roomCode: json['roomCode']?.toString() ?? '',
      hostDeviceId: json['hostDeviceId']?.toString() ?? '',
      hostDeviceName: json['hostDeviceName']?.toString() ?? 'Host',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      version: (json['version'] as num?)?.toInt() ?? 1,
      playbackState: json['playbackState'] != null && json['playbackState'] is Map
          ? RoomPlaybackState.fromJson(json['playbackState'] as Map<dynamic, dynamic>)
          : const RoomPlaybackState(),
      devices: devMap,
    );
  }

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'roomCode': roomCode,
        'hostDeviceId': hostDeviceId,
        'hostDeviceName': hostDeviceName,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'version': version,
        'playbackState': playbackState.toJson(),
        'devices': devices.map((k, v) => MapEntry(k, v.toJson())),
      };
}

// ── ISAI Connect (Multi-Device Remote Control) Models ──────────────────────

class ConnectDevice {
  final String deviceId;
  final String deviceName;
  final String platform;
  final int lastActiveAt;
  final bool isActive;

  const ConnectDevice({
    required this.deviceId,
    required this.deviceName,
    this.platform = 'android',
    this.lastActiveAt = 0,
    this.isActive = true,
  });

  factory ConnectDevice.fromJson(Map<dynamic, dynamic> json) => ConnectDevice(
        deviceId: json['deviceId']?.toString() ?? '',
        deviceName: json['deviceName']?.toString() ?? 'Device',
        platform: json['platform']?.toString() ?? 'android',
        lastActiveAt: (json['lastActiveAt'] as num?)?.toInt() ?? 0,
        isActive: json['isActive'] == true,
      );

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'platform': platform,
        'lastActiveAt': lastActiveAt,
        'isActive': isActive,
      };
}

class ConnectPlaybackState {
  final String currentDeviceId;
  final String currentSongId;
  final String currentTitle;
  final String currentArtist;
  final String currentArtwork;
  final String currentAudioUrl;
  final int durationMs;
  final int positionMs;
  final bool isPlaying;
  final double volume;
  final bool shuffle;
  final String repeatMode;
  final int queueIndex;
  final int updatedAt;
  final String updatedByDeviceId;

  const ConnectPlaybackState({
    this.currentDeviceId = '',
    this.currentSongId = '',
    this.currentTitle = '',
    this.currentArtist = '',
    this.currentArtwork = '',
    this.currentAudioUrl = '',
    this.durationMs = 0,
    this.positionMs = 0,
    this.isPlaying = false,
    this.volume = 1.0,
    this.shuffle = false,
    this.repeatMode = 'OFF',
    this.queueIndex = 0,
    this.updatedAt = 0,
    this.updatedByDeviceId = '',
  });

  Song? toSong() {
    if (currentSongId.isEmpty) return null;
    return Song(
      videoId: currentSongId,
      title: currentTitle,
      channelTitle: currentArtist,
      thumbnailUrl: currentArtwork,
      audioUrl: currentAudioUrl,
      durationMs: durationMs,
    );
  }

  factory ConnectPlaybackState.fromJson(Map<dynamic, dynamic> json) => ConnectPlaybackState(
        currentDeviceId: json['currentDeviceId']?.toString() ?? '',
        currentSongId: json['currentSongId']?.toString() ?? '',
        currentTitle: json['currentTitle']?.toString() ?? '',
        currentArtist: json['currentArtist']?.toString() ?? '',
        currentArtwork: json['currentArtwork']?.toString() ?? '',
        currentAudioUrl: json['currentAudioUrl']?.toString() ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
        isPlaying: json['isPlaying'] == true,
        volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
        shuffle: json['shuffle'] == true,
        repeatMode: json['repeatMode']?.toString() ?? 'OFF',
        queueIndex: (json['queueIndex'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
        updatedByDeviceId: json['updatedByDeviceId']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'currentDeviceId': currentDeviceId,
        'currentSongId': currentSongId,
        'currentTitle': currentTitle,
        'currentArtist': currentArtist,
        'currentArtwork': currentArtwork,
        'currentAudioUrl': currentAudioUrl,
        'durationMs': durationMs,
        'positionMs': positionMs,
        'isPlaying': isPlaying,
        'volume': volume,
        'shuffle': shuffle,
        'repeatMode': repeatMode,
        'queueIndex': queueIndex,
        'updatedAt': updatedAt,
        'updatedByDeviceId': updatedByDeviceId,
      };
}

class ConnectRemoteCommand {
  final String action; // PLAY, PAUSE, NEXT, PREV, SEEK, SET_VOLUME, PLAY_SONG
  final String targetDeviceId;
  final int positionMs;
  final String songId;
  final String songTitle;
  final String songArtist;
  final String songArtwork;
  final String songAudioUrl;
  final int timestamp;
  final String issuedByDeviceId;
  final double volume;

  const ConnectRemoteCommand({
    this.action = '',
    this.targetDeviceId = '',
    this.positionMs = 0,
    this.songId = '',
    this.songTitle = '',
    this.songArtist = '',
    this.songArtwork = '',
    this.songAudioUrl = '',
    this.timestamp = 0,
    this.issuedByDeviceId = '',
    this.volume = 1.0,
  });

  factory ConnectRemoteCommand.fromJson(Map<dynamic, dynamic> json) => ConnectRemoteCommand(
        action: json['action']?.toString() ?? '',
        targetDeviceId: json['targetDeviceId']?.toString() ?? '',
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
        songId: json['songId']?.toString() ?? '',
        songTitle: json['songTitle']?.toString() ?? '',
        songArtist: json['songArtist']?.toString() ?? '',
        songArtwork: json['songArtwork']?.toString() ?? '',
        songAudioUrl: json['songAudioUrl']?.toString() ?? '',
        timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
        issuedByDeviceId: json['issuedByDeviceId']?.toString() ?? '',
        volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      );

  Map<String, dynamic> toJson() => {
        'action': action,
        'targetDeviceId': targetDeviceId,
        'positionMs': positionMs,
        'songId': songId,
        'songTitle': songTitle,
        'songArtist': songArtist,
        'songArtwork': songArtwork,
        'songAudioUrl': songAudioUrl,
        'timestamp': timestamp,
        'issuedByDeviceId': issuedByDeviceId,
        'volume': volume,
      };
}
