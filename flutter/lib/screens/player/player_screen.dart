// player_screen.dart
// Full player screen for ISAI - Tamil Music Streaming App
// Rich modern dark UI with Vinyl mode, Album Card mode, Up Next/Played/All Queue tabs,
// lyrics view, equalizer animations, audio quality, playback speed, and sleep timer.

import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import '../../models/models.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../theme/app_theme.dart';
import '../../util/relevance_engine.dart';
import '../../models/connect_models.dart';
import '../../services/listen_together_service.dart';
import '../../services/isai_connect_service.dart';
import '../../providers/connect_providers.dart';
import '../../widgets/add_to_playlist_dialog.dart';
import '../../widgets/equalizer_bars.dart';
import '../../widgets/listen_together_bottom_sheet.dart';
import '../../widgets/isai_connect_bottom_sheet.dart';

enum PlayerVisualMode {
  albumCard,
  vinyl,
}

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with SingleTickerProviderStateMixin {
  PlayerVisualMode _visualMode = PlayerVisualMode.albumCard;
  late final AnimationController _rotationController;
  double _previousVolume = 0.8;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 13),
    );
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  void _syncRotation(bool isPlaying) {
    if (isPlaying && !_rotationController.isAnimating) {
      _rotationController.repeat();
    } else if (!isPlaying && _rotationController.isAnimating) {
      _rotationController.stop();
    }
  }

  void _showQualityDialog(BuildContext context, String currentQuality) {
    const qualities = ['320kbps HD', '160kbps HQ', '96kbps SD'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Streaming Audio Quality',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: qualities.map((q) {
            final isSelected = q == currentQuality;
            return ListTile(
              leading: Icon(
                isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: isSelected ? AppTheme.primary : AppTheme.onSurfaceVariant,
              ),
              title: Text(q,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppTheme.onSurfaceVariant,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  )),
              subtitle: Text(
                q.contains('320')
                    ? 'Master audio quality (AAC Direct CDN)'
                    : q.contains('160')
                        ? 'High clarity (Recommended on mobile data)'
                        : 'Data saver mode',
                style: const TextStyle(fontSize: 11, color: AppTheme.onSurfaceVariant),
              ),
              onTap: () {
                ref.read(playerProvider.notifier).setAudioQuality(q);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Audio Quality set to $q')),
                );
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showSleepTimerDialog(BuildContext context, int? currentMinutes) {
    const timers = [
      MapEntry('Off', null),
      MapEntry('15 minutes', 15),
      MapEntry('30 minutes', 30),
      MapEntry('45 minutes', 45),
      MapEntry('60 minutes', 60),
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Sleep Timer',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: timers.map((entry) {
            final isSelected = entry.value == currentMinutes;
            return ListTile(
              leading: Icon(
                isSelected ? Icons.alarm_on_rounded : Icons.alarm_rounded,
                color: isSelected ? AppTheme.primary : AppTheme.onSurfaceVariant,
              ),
              title: Text(entry.key,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppTheme.onSurfaceVariant,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  )),
              onTap: () {
                ref.read(playerProvider.notifier).setSleepTimer(entry.value);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(entry.value == null
                        ? 'Sleep timer turned off'
                        : 'Sleep timer set for ${entry.value} minutes'),
                  ),
                );
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerProvider);
    final song = playerState.currentSong;

    if (song == null) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Text('No song playing', style: TextStyle(color: AppTheme.onSurfaceVariant)),
        ),
      );
    }

    _syncRotation(playerState.isPlaying);

    final isFav = ref.watch(
        libraryProvider.select((l) => l.favorites.any((s) => s.videoId == song.videoId)));

    final artworkUrl = RelevanceEngine.getSafeThumbnailUrl(
      song.thumbnailUrl,
      videoId: song.videoId,
    );

    final currentRoom = ref.watch(currentRoomProvider);
    final myDeviceId = ListenTogetherService.instance.deviceId;
    final isHost = currentRoom != null && currentRoom.hostDeviceId == myDeviceId;
    final isaiPlayback = ref.watch(isaiPlaybackStateProvider);
    final isaiDevices = ref.watch(isaiDevicesProvider);
    final isRemoteActive = isaiPlayback != null &&
        isaiPlayback.currentDeviceId.isNotEmpty &&
        isaiPlayback.currentDeviceId != IsaiConnectService.instance.deviceId;
    final activeDeviceName = isRemoteActive
        ? isaiDevices
            .firstWhere(
              (d) => d.deviceId == isaiPlayback.currentDeviceId,
              orElse: () => ConnectDevice(
                deviceId: isaiPlayback.currentDeviceId,
                deviceName: 'Remote Device',
                platform: 'device',
                lastActiveAt: 0,
              ),
            )
            .deviceName
        : '';

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          children: [
            const Text(
              'PLAYING FROM ISAI',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 2.0,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              song.language.isNotEmpty ? '${song.language.toUpperCase()} HITS' : 'TAMIL MASTER HITS',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          // Connect Devices Button
          IconButton(
            tooltip: 'ISAI Connect',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.devices_rounded,
                  color: isRemoteActive ? const Color(0xFF06B6D4) : Colors.white,
                ),
                if (isRemoteActive)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF06B6D4),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () => IsaiConnectBottomSheet.show(context),
          ),
          // Listen Together (Room) Button
          IconButton(
            tooltip: 'Party Room (Listen Together)',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.groups_rounded,
                  color: currentRoom != null ? const Color(0xFF10B981) : Colors.white,
                ),
                if (currentRoom != null)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () => ListenTogetherBottomSheet.show(context, currentSong: song),
          ),
          // Visual Mode toggle (Album Card vs Vinyl)
          IconButton(
            tooltip: _visualMode == PlayerVisualMode.vinyl ? 'Card View' : 'Vinyl View',
            icon: Icon(
              _visualMode == PlayerVisualMode.vinyl
                  ? Icons.photo_size_select_actual_rounded
                  : Icons.album_rounded,
              color: Colors.white,
            ),
            onPressed: () {
              setState(() {
                _visualMode = _visualMode == PlayerVisualMode.vinyl
                    ? PlayerVisualMode.albumCard
                    : PlayerVisualMode.vinyl;
              });
            },
          ),
          // More Menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            color: AppTheme.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            onSelected: (val) {
              switch (val) {
                case 'room':
                  ListenTogetherBottomSheet.show(context, currentSong: song);
                  break;
                case 'connect':
                  IsaiConnectBottomSheet.show(context);
                  break;
                case 'quality':
                  _showQualityDialog(context, playerState.audioQuality);
                  break;
                case 'timer':
                  _showSleepTimerDialog(context, playerState.sleepTimerMinutes);
                  break;
                case 'playlist':
                  AddToPlaylistDialog.show(context, song);
                  break;
                case 'share':
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          '🎶 Listening to "${song.title}" by ${song.channelTitle} on ISAI Music!\nhttps://saavn.me/s/${song.videoId}',
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Song link copied to clipboard!')),
                  );
                  break;
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'room',
                child: Row(
                  children: [
                    const Icon(Icons.groups_rounded, color: Color(0xFF10B981), size: 20),
                    const SizedBox(width: 12),
                    Text(
                      currentRoom != null
                          ? 'Room: ${currentRoom.roomId} (${currentRoom.devices.length}/3)'
                          : 'Listen Together (Party Room)',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'connect',
                child: Row(
                  children: [
                    Icon(Icons.devices_rounded, color: Color(0xFF06B6D4), size: 20),
                    SizedBox(width: 12),
                    Text('ISAI Connect (Devices)', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              PopupMenuItem(
                value: 'quality',
                child: Row(
                  children: [
                    const Icon(Icons.high_quality_rounded, color: AppTheme.primary, size: 20),
                    const SizedBox(width: 12),
                    Text('Audio Quality (${playerState.audioQuality})',
                        style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'timer',
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: Color(0xFFFFB300), size: 20),
                    const SizedBox(width: 12),
                    Text(
                      playerState.sleepTimerMinutes != null
                          ? 'Sleep Timer (${playerState.sleepTimerMinutes}m)'
                          : 'Sleep Timer (Off)',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'playlist',
                child: Row(
                  children: [
                    Icon(Icons.playlist_add_rounded, color: Colors.white70, size: 20),
                    SizedBox(width: 12),
                    Text('Add to Playlist', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'share',
                child: Row(
                  children: [
                    Icon(Icons.share_rounded, color: Colors.white70, size: 20),
                    SizedBox(width: 12),
                    Text('Share Song', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            children: [
              const Spacer(flex: 1),

              // ── Active Room or Remote Playback Banner ───────────────
              if (currentRoom != null) ...[
                GestureDetector(
                  onTap: () => ListenTogetherBottomSheet.show(context, currentSong: song),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isHost
                              ? '👑 Room ${currentRoom.roomId} (Host • ${currentRoom.devices.length}/3)'
                              : '🎧 Room ${currentRoom.roomId} (Synced with ${currentRoom.hostDeviceName})',
                          style: const TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Color(0xFF10B981),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ] else if (isRemoteActive) ...[
                GestureDetector(
                  onTap: () => IsaiConnectBottomSheet.show(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF06B6D4).withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.devices_rounded, size: 14, color: Color(0xFF06B6D4)),
                        const SizedBox(width: 8),
                        Text(
                          'Playing on $activeDeviceName',
                          style: const TextStyle(
                            color: Color(0xFF06B6D4),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Color(0xFF06B6D4),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // ── Center Artwork / Vinyl View ────────────────────────
              GestureDetector(
                onTap: () {
                  setState(() {
                    _visualMode = _visualMode == PlayerVisualMode.vinyl
                        ? PlayerVisualMode.albumCard
                        : PlayerVisualMode.vinyl;
                  });
                },
                child: Center(
                  child: _visualMode == PlayerVisualMode.vinyl
                      ? _buildVinylDisc(context, song, artworkUrl, playerState.isPlaying)
                      : _buildAlbumCard(context, song, artworkUrl),
                ),
              ),

              const Spacer(flex: 1),

              // ── Song Title & Channel Title & Action Icons ──────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          song.channelTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppTheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add to Playlist',
                    icon: const Icon(Icons.playlist_add_rounded,
                        color: AppTheme.onSurfaceVariant, size: 28),
                    onPressed: () => AddToPlaylistDialog.show(context, song),
                  ),
                  IconButton(
                    tooltip: 'Favorite',
                    icon: Icon(
                      isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFav ? const Color(0xFFFF4081) : AppTheme.onSurfaceVariant,
                      size: 28,
                    ),
                    onPressed: () {
                      ref.read(libraryProvider.notifier).toggleFavorite(song);
                    },
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ── Seek Bar & Timers ──────────────────────────────────
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                  activeTrackColor: AppTheme.sunsetPink,
                  inactiveTrackColor: AppTheme.indigoWave,
                  thumbColor: AppTheme.sunsetPink,
                ),
                child: Slider(
                  value: playerState.progressFraction,
                  onChanged: (fraction) {
                    final targetMs =
                        (fraction * playerState.duration.inMilliseconds).round();
                    ref
                        .read(playerProvider.notifier)
                        .seekTo(Duration(milliseconds: targetMs));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      playerState.formattedPosition,
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.moonlightBlue, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      playerState.formattedDuration,
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.moonlightBlue, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // ── Playback Controls ──────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Shuffle Button
                  IconButton(
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: playerState.isShuffle
                          ? AppTheme.neonViolet
                          : AppTheme.moonlightBlue.withValues(alpha: 0.7),
                    ),
                    onPressed: () {
                      ref.read(playerProvider.notifier).toggleShuffle();
                    },
                  ),

                  // Previous Track Button
                  IconButton(
                    iconSize: 38,
                    icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
                    onPressed: () {
                      ref.read(playerProvider.notifier).playPrevious();
                    },
                  ),

                  // Main Play / Pause Button with Spinner
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.sunsetPink, Color(0xFFF472B6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.sunsetPink.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: playerState.isLoading
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: AppTheme.deepNight,
                              ),
                            )
                          : IconButton(
                              iconSize: 36,
                              icon: Icon(
                                playerState.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: AppTheme.deepNight,
                              ),
                              onPressed: () {
                                ref.read(playerProvider.notifier).togglePlayPause();
                              },
                            ),
                    ),
                  ),

                  // Next Track Button
                  IconButton(
                    iconSize: 38,
                    icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                    onPressed: () {
                      ref.read(playerProvider.notifier).playNext();
                    },
                  ),

                  // Loop Button
                  IconButton(
                    icon: Icon(
                      playerState.loopMode == LoopMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      color: playerState.loopMode != LoopMode.off
                          ? AppTheme.neonViolet
                          : AppTheme.moonlightBlue.withValues(alpha: 0.7),
                    ),
                    onPressed: () {
                      ref.read(playerProvider.notifier).cycleLoopMode();
                    },
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // ── Modern Sound / Volume Adjustment Bar ──────────────
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      icon: Icon(
                        playerState.volume <= 0.001
                            ? Icons.volume_off_rounded
                            : playerState.volume < 0.5
                                ? Icons.volume_down_rounded
                                : Icons.volume_up_rounded,
                        color: playerState.volume > 0.001
                            ? AppTheme.neonViolet
                            : AppTheme.moonlightBlue,
                      ),
                      onPressed: () {
                        if (playerState.volume > 0.001) {
                          _previousVolume = playerState.volume;
                          ref.read(playerProvider.notifier).setVolume(0.0);
                        } else {
                          ref.read(playerProvider.notifier).setVolume(
                              _previousVolume > 0.05 ? _previousVolume : 0.8);
                        }
                      },
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3.5,
                          thumbShape:
                              const RoundSliderThumbShape(enabledThumbRadius: 6),
                          overlayShape:
                              const RoundSliderOverlayShape(overlayRadius: 14),
                          activeTrackColor: AppTheme.neonViolet,
                          inactiveTrackColor: AppTheme.surfaceVariant,
                          thumbColor: AppTheme.sunsetPink,
                        ),
                        child: Slider(
                          value: playerState.volume.clamp(0.0, 1.0),
                          onChanged: (vol) {
                            ref.read(playerProvider.notifier).setVolume(vol);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.neonViolet.withValues(alpha: 0.3),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '${(playerState.volume * 100).round()}%',
                        style: const TextStyle(
                          color: AppTheme.neonViolet,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // ── Quick Info Chips (Quality, Timer) ───────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => _showQualityDialog(context, playerState.audioQuality),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.divider, width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.hd_rounded, size: 14, color: AppTheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            playerState.audioQuality,
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // ISAI Connect Chip
                  GestureDetector(
                    onTap: () => IsaiConnectBottomSheet.show(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isRemoteActive
                            ? const Color(0xFF06B6D4).withValues(alpha: 0.2)
                            : AppTheme.surfaceVariant.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isRemoteActive
                              ? const Color(0xFF06B6D4)
                              : AppTheme.divider,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.devices_rounded,
                            size: 14,
                            color: Color(0xFF06B6D4),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isRemoteActive ? activeDeviceName : 'ISAI Connect',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isRemoteActive
                                  ? const Color(0xFF06B6D4)
                                  : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (playerState.sleepTimerMinutes != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFB300).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFFFB300).withValues(alpha: 0.4), width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.alarm_on_rounded, size: 14, color: Color(0xFFFFB300)),
                          const SizedBox(width: 4),
                          Text(
                            '${playerState.sleepTimerMinutes}m',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFFFB300)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 12),

              // ── YouTube Music Style UP NEXT Bottom Bar ──────────────
              Builder(
                builder: (context) {
                  final queue = playerState.queue;
                  final currentIndex = playerState.queueIndex;
                  final nextSong = (currentIndex + 1 < queue.length)
                      ? queue[currentIndex + 1]
                      : null;

                  return GestureDetector(
                    onTap: () => _showQueueBottomSheet(context, ref, playerState),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF00F0FF).withValues(alpha: 0.14),
                            AppTheme.surfaceVariant.withValues(alpha: 0.85),
                            const Color(0xFFFF2A85).withValues(alpha: 0.14),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00F0FF).withValues(alpha: 0.18),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.queue_music_rounded,
                                    color: Color(0xFF00F0FF),
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'UP NEXT',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        nextSong != null
                                            ? 'Next: ${nextSong.title}'
                                            : 'Queue finished • Tap to view all',
                                        style: const TextStyle(
                                          color: AppTheme.onSurfaceVariant,
                                          fontSize: 11,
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
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${queue.length} Songs',
                                  style: const TextStyle(
                                    color: Color(0xFF00F0FF),
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.keyboard_arrow_up_rounded,
                                color: Color(0xFF00F0FF),
                                size: 20,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ── Album Card Widget ───────────────────────────────────────────────────────
  Widget _buildAlbumCard(BuildContext context, Song song, String artworkUrl) {
    final media = MediaQuery.of(context);
    final size = math.min(media.size.width * 0.74, media.size.height * 0.30);
    return Hero(
      tag: 'artwork_${song.videoId}',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.25),
              blurRadius: 36,
              spreadRadius: 4,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CachedNetworkImage(
            imageUrl: artworkUrl,
            fit: BoxFit.cover,
            errorWidget: (ctx, _, dynamic _) => Container(
              color: AppTheme.surfaceVariant,
              child: const Center(
                child: Icon(Icons.music_note_rounded, size: 64, color: AppTheme.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Vinyl Disc Widget with 360 Rotation ─────────────────────────────────────
  Widget _buildVinylDisc(
      BuildContext context, Song song, String artworkUrl, bool isPlaying) {
    final media = MediaQuery.of(context);
    final size = math.min(media.size.width * 0.72, media.size.height * 0.30);
    return Stack(
      alignment: Alignment.center,
      children: [
        // Pulsing glowing aura
        Container(
          width: size * 0.95,
          height: size * 0.95,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: isPlaying ? 0.35 : 0.15),
                blurRadius: 40,
                spreadRadius: 8,
              ),
            ],
          ),
        ),

        // Rotating Vinyl Record
        AnimatedBuilder(
          animation: _rotationController,
          builder: (context, child) {
            return Transform.rotate(
              angle: _rotationController.value * 2 * math.pi,
              child: child,
            );
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [
                  Color(0xFF1E1E24),
                  Color(0xFF0F0F14),
                  Color(0xFF1B1B22),
                  Color(0xFF09090C),
                ],
                stops: [0.35, 0.65, 0.85, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.8),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
              border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1.5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Grooved vinyl concentric rings
                ...List.generate(4, (i) {
                  final ringSize = size * (0.55 + (i * 0.1));
                  return Container(
                    width: ringSize,
                    height: ringSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.04),
                        width: 1,
                      ),
                    ),
                  );
                }),

                // Center Album Artwork Label
                ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: artworkUrl,
                    width: size * 0.42,
                    height: size * 0.42,
                    fit: BoxFit.cover,
                  ),
                ),

                // Spindle hole in center
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.background,
                    border: Border.all(color: Colors.white54, width: 2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Up Next / Played / All Queue Bottom Sheet ───────────────────────────────
  void _showQueueBottomSheet(
      BuildContext context, WidgetRef ref, PlayerState initialPlayerState) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final playerState = ref.watch(playerProvider);
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final sheetBg = isDark ? const Color(0xFF13131C) : Colors.white;
            final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
            final subtitleColor =
                isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
            final dividerColor =
                isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

            final upNextSongs = playerState.queue
                .skip(playerState.queueIndex + 1)
                .toList();
            final playedSongs = playerState.queue
                .take(playerState.queueIndex)
                .toList();
            final allQueueSongs = playerState.queue;

            return DefaultTabController(
              length: 3,
              child: Container(
                height: MediaQuery.of(context).size.height * 0.78,
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppTheme.surfaceVariant
                              : const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Top Queue Header with Title, Count & Clear Action
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color:
                                      AppTheme.primary.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.queue_music_rounded,
                                  color: AppTheme.primary,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Playing Queue',
                                    style: TextStyle(
                                      color: titleColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    '${allQueueSongs.length} Songs in Queue • Drag ≡ to reorder',
                                    style: TextStyle(
                                      color: subtitleColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              if (upNextSongs.isNotEmpty)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                  ),
                                  icon: const Icon(Icons.clear_all_rounded,
                                      size: 16, color: Color(0xFFFF4081)),
                                  label: const Text(
                                    'Clear Up Next',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFFF4081),
                                        fontWeight: FontWeight.w600),
                                  ),
                                  onPressed: () {
                                    ref
                                        .read(playerProvider.notifier)
                                        .clearQueueExceptCurrent();
                                  },
                                ),
                              IconButton(
                                icon: Icon(Icons.close_rounded,
                                    color: subtitleColor, size: 20),
                                onPressed: () => Navigator.of(ctx).pop(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    TabBar(
                      indicatorColor: AppTheme.primary,
                      indicatorWeight: 3,
                      labelColor: isDark ? Colors.white : AppTheme.primary,
                      unselectedLabelColor: subtitleColor,
                      labelStyle: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                      tabs: [
                        Tab(text: 'Up Next (${upNextSongs.length})'),
                        Tab(text: 'All Queue (${allQueueSongs.length})'),
                        Tab(text: 'Played (${playedSongs.length})'),
                      ],
                    ),
                    Divider(color: dividerColor, height: 1),

                    Expanded(
                      child: TabBarView(
                        children: [
                          // 1. Up Next (Reorderable & Removable)
                          _buildInteractiveQueueList(
                            context: context,
                            songs: upNextSongs,
                            startIndex: playerState.queueIndex + 1,
                            playerState: playerState,
                            ref: ref,
                            emptyMsg:
                                'No tracks coming up next\nSearch or browse to add more songs',
                            canReorder: true,
                            onReorderItem: (oldIdx, newIdx) {
                              ref
                                  .read(playerProvider.notifier)
                                  .reorderUpNext(oldIdx, newIdx);
                            },
                          ),
                          // 2. All Queue (Reorderable & Removable)
                          _buildInteractiveQueueList(
                            context: context,
                            songs: allQueueSongs,
                            startIndex: 0,
                            playerState: playerState,
                            ref: ref,
                            emptyMsg: 'Queue is empty',
                            canReorder: true,
                            onReorderItem: (oldIdx, newIdx) {
                              ref
                                  .read(playerProvider.notifier)
                                  .reorderQueue(oldIdx, newIdx);
                            },
                          ),
                          // 3. Played
                          _buildInteractiveQueueList(
                            context: context,
                            songs: playedSongs,
                            startIndex: 0,
                            playerState: playerState,
                            ref: ref,
                            emptyMsg: 'No previously played tracks',
                            canReorder: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInteractiveQueueList({
    required BuildContext context,
    required List<Song> songs,
    required int startIndex,
    required PlayerState playerState,
    required WidgetRef ref,
    required String emptyMsg,
    bool canReorder = false,
    void Function(int oldIndex, int newIndex)? onReorderItem,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor =
        isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);

    if (songs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.queue_music_rounded,
                  size: 48, color: subtitleColor.withValues(alpha: 0.4)),
              const SizedBox(height: 12),
              Text(
                emptyMsg,
                textAlign: TextAlign.center,
                style:
                    TextStyle(color: subtitleColor, fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    if (canReorder && onReorderItem != null) {
      return ReorderableListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        buildDefaultDragHandles: false,
        itemCount: songs.length,
        onReorderItem: onReorderItem,
        itemBuilder: (context, i) {
          final song = songs[i];
          final actualIndex = startIndex + i;
          final isCurrent = actualIndex == playerState.queueIndex;

          return _buildQueueItem(
            key: ValueKey('queue_reorder_${song.videoId}'),
            context: context,
            song: song,
            itemIndex: i,
            actualIndex: actualIndex,
            isCurrent: isCurrent,
            isDark: isDark,
            titleColor: titleColor,
            subtitleColor: subtitleColor,
            playerState: playerState,
            ref: ref,
            showDragHandle: true,
          );
        },
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final song = songs[i];
        final actualIndex = startIndex + i;
        final isCurrent = actualIndex == playerState.queueIndex;

        return _buildQueueItem(
          key: ValueKey('played_${song.videoId}_$actualIndex'),
          context: context,
          song: song,
          itemIndex: i,
          actualIndex: actualIndex,
          isCurrent: isCurrent,
          isDark: isDark,
          titleColor: titleColor,
          subtitleColor: subtitleColor,
          playerState: playerState,
          ref: ref,
          showDragHandle: false,
        );
      },
    );
  }

  Widget _buildQueueItem({
    required Key key,
    required BuildContext context,
    required Song song,
    required int itemIndex,
    required int actualIndex,
    required bool isCurrent,
    required bool isDark,
    required Color titleColor,
    required Color subtitleColor,
    required PlayerState playerState,
    required WidgetRef ref,
    required bool showDragHandle,
  }) {
    final tile = Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isCurrent
            ? AppTheme.primary.withValues(alpha: isDark ? 0.16 : 0.10)
            : (isDark ? const Color(0xFF1A1A26) : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrent
              ? AppTheme.primary.withValues(alpha: 0.5)
              : (isDark ? Colors.transparent : const Color(0xFFE2E8F0)),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: RelevanceEngine.getSafeThumbnailUrl(
              song.thumbnailUrl,
              videoId: song.videoId,
            ),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
          ),
        ),
        title: Text(
          song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
            color: isCurrent ? AppTheme.primary : titleColor,
            fontSize: 13.5,
          ),
        ),
        subtitle: Text(
          song.channelTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: subtitleColor),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCurrent) ...[
              EqualizerBars(isPlaying: playerState.isPlaying),
              const SizedBox(width: 4),
            ],
            // Remove Song from Queue Button
            IconButton(
              tooltip: 'Remove from queue',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFEF4444),
                size: 20,
              ),
              onPressed: () {
                ref
                    .read(playerProvider.notifier)
                    .removeAtQueueIndex(actualIndex);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(milliseconds: 1400),
                    content: Text('Removed "${song.title}" from queue'),
                  ),
                );
              },
            ),
            // Drag Handle to Reorder
            if (showDragHandle)
              ReorderableDragStartListener(
                index: itemIndex,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  color: Colors.transparent,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                    size: 24,
                  ),
                ),
              ),
          ],
        ),
        onTap: () {
          ref.read(playerProvider.notifier).playQueue(
                playerState.queue,
                startIndex: actualIndex,
              );
        },
      ),
    );

    if (showDragHandle) {
      // In Reorderable list: top-level element has the stable key and supports both instant handle drag & long-press tile drag
      return KeyedSubtree(
        key: key,
        child: ReorderableDelayedDragStartListener(
          index: itemIndex,
          child: tile,
        ),
      );
    }

    // In Played tab: supports swipe to dismiss
    return Dismissible(
      key: key,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Remove',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            SizedBox(width: 6),
            Icon(Icons.delete_rounded, color: Colors.white, size: 20),
          ],
        ),
      ),
      onDismissed: (_) {
        ref.read(playerProvider.notifier).removeAtQueueIndex(actualIndex);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 1400),
            content: Text('Removed "${song.title}" from queue'),
          ),
        );
      },
      child: tile,
    );
  }
}
