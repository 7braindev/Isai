import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/connect_models.dart';
import '../models/models.dart';
import '../services/cloud_library_service.dart';
import '../services/isai_connect_service.dart';
import '../services/listen_together_service.dart';
import 'auth_provider.dart';
import 'home_provider.dart';
import 'player_provider.dart';

final listenTogetherServiceProvider = Provider<ListenTogetherService>((ref) {
  final service = ListenTogetherService.instance;

  // Wire up guest audio hooks to PlayerNotifier
  service.onGetCurrentSong = () => ref.read(playerProvider).currentSong;
  service.onGetIsPlaying = () => ref.read(playerProvider).isPlaying;

  service.onGuestPlaySongRequested = (song, positionSec, shouldPlay) {
    debugPrint('[ListenTogetherBridge] onGuestPlaySongRequested: "${song.title}" at ${positionSec}s (shouldPlay=$shouldPlay, audioUrl=${song.audioUrl})');
    ref.read(playerProvider.notifier).playSong(
          song,
          openFullPlayer: false,
          startPositionSec: positionSec,
          autoPlay: shouldPlay,
          isUserPlaylist: true,
          isGuestSync: true,
        );
  };

  service.onGuestPlayStateChanged = (shouldPlay) {
    debugPrint('[ListenTogetherBridge] onGuestPlayStateChanged: shouldPlay=$shouldPlay');
    final player = ref.read(playerProvider.notifier);
    if (shouldPlay) {
      player.resume();
    } else {
      player.pause();
    }
  };

  service.onGuestSeekRequested = (posSec) {
    ref.read(playerProvider.notifier).seekTo(
          Duration(milliseconds: (posSec * 1000).round()),
        );
  };

  service.onGuestVolumeChanged = (volumePercent) {
    ref.read(playerProvider.notifier).setVolume(volumePercent / 100.0);
  };

  service.onGetCurrentPositionSec = () {
    return ref.read(playerProvider).position.inMilliseconds / 1000.0;
  };

  return service;
});

final isaiConnectServiceProvider = Provider<IsaiConnectService>((ref) {
  final service = IsaiConnectService.instance;

  // Wire up remote control hooks to PlayerNotifier
  service.onRemotePlay = () => ref.read(playerProvider.notifier).resume();
  service.onRemotePause = () => ref.read(playerProvider.notifier).pause();
  service.onRemoteNext = () => ref.read(playerProvider.notifier).playNext();
  service.onRemotePrevious = () => ref.read(playerProvider.notifier).playPrevious();
  service.onRemoteSeek = (pos) => ref.read(playerProvider.notifier).seekTo(pos);
  service.onRemoteVolume = (vol) => ref.read(playerProvider.notifier).setVolume(vol);
  service.onRemotePlaySong = (song, startPos) {
    ref.read(playerProvider.notifier).playSong(
          song,
          openFullPlayer: false,
          startPositionSec: startPos.inMilliseconds / 1000.0,
          autoPlay: true,
          isUserPlaylist: true,
        );
  };

  return service;
});

/// Bridge Provider to keep services connected to Riverpod life-cycle
final connectBridgeProvider = Provider<void>((ref) {
  ref.watch(listenTogetherServiceProvider);
  ref.watch(isaiConnectServiceProvider);

  // Sync user profile with IsaiConnectService & CloudLibraryService
  final user = ref.watch(userProfileProvider);
  if (user != null && user.email.isNotEmpty) {
    IsaiConnectService.instance.setUser(user.email, user.id);
    CloudLibraryService.instance.syncAllUserData().then((_) {
      ref.read(libraryProvider.notifier).reloadFromStorage();
    });
  }
});

// ── ValueNotifier Adapter for Riverpod ───────────────────────────────────────

class ValueNotifierAdapter<T> extends StateNotifier<T> {
  final ValueNotifier<T> _notifier;
  late final VoidCallback _listener;

  ValueNotifierAdapter(this._notifier) : super(_notifier.value) {
    _listener = () => state = _notifier.value;
    _notifier.addListener(_listener);
  }

  @override
  void dispose() {
    _notifier.removeListener(_listener);
    super.dispose();
  }
}

// ── ValueNotifier Bridged Providers ──────────────────────────────────────────

final currentRoomProvider =
    StateNotifierProvider<ValueNotifierAdapter<RoomData?>, RoomData?>((ref) {
  final service = ref.watch(listenTogetherServiceProvider);
  return ValueNotifierAdapter<RoomData?>(service.currentRoom);
});

final roomSyncStatusProvider =
    StateNotifierProvider<ValueNotifierAdapter<RoomSyncStatus>, RoomSyncStatus>((ref) {
  final service = ref.watch(listenTogetherServiceProvider);
  return ValueNotifierAdapter<RoomSyncStatus>(service.syncStatus);
});

final isaiDevicesProvider =
    StateNotifierProvider<ValueNotifierAdapter<List<ConnectDevice>>, List<ConnectDevice>>((ref) {
  final service = ref.watch(isaiConnectServiceProvider);
  return ValueNotifierAdapter<List<ConnectDevice>>(service.devices);
});

final isaiPlaybackStateProvider =
    StateNotifierProvider<ValueNotifierAdapter<ConnectPlaybackState?>, ConnectPlaybackState?>((ref) {
  final service = ref.watch(isaiConnectServiceProvider);
  return ValueNotifierAdapter<ConnectPlaybackState?>(service.playbackState);
});

final isMultiDeviceSeparateProvider =
    StateNotifierProvider<ValueNotifierAdapter<bool>, bool>((ref) {
  final service = ref.watch(isaiConnectServiceProvider);
  return ValueNotifierAdapter<bool>(service.isMultiDeviceSeparate);
});

final publicPlaylistsProvider =
    StateNotifierProvider<ValueNotifierAdapter<List<UserPlaylist>>, List<UserPlaylist>>((ref) {
  return ValueNotifierAdapter<List<UserPlaylist>>(CloudLibraryService.instance.publicPlaylists);
});
