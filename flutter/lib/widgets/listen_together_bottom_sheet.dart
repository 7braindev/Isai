// listen_together_bottom_sheet.dart
// Glassmorphic Modal Bottom Sheet for Listen Together (Party Room) in ISAI

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../models/connect_models.dart';
import '../services/listen_together_service.dart';
import '../providers/connect_providers.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

void showListenTogetherBottomSheet(BuildContext context, {Song? currentSong}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => ListenTogetherBottomSheet(currentSong: currentSong),
  );
}

class ListenTogetherBottomSheet extends ConsumerStatefulWidget {
  final Song? currentSong;
  const ListenTogetherBottomSheet({super.key, this.currentSong});

  static void show(BuildContext context, {Song? currentSong}) {
    showListenTogetherBottomSheet(context, currentSong: currentSong);
  }

  @override
  ConsumerState<ListenTogetherBottomSheet> createState() => _ListenTogetherBottomSheetState();
}

class _ListenTogetherBottomSheetState extends ConsumerState<ListenTogetherBottomSheet> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(listenTogetherServiceProvider);
    final room = ref.watch(currentRoomProvider);
    final status = ref.watch(roomSyncStatusProvider);
    final playerState = ref.watch(playerProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF14141E) : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final cardBg = isDark ? AppTheme.surface : const Color(0xFFF1F5F9);
    final cardBorder = isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE2E8F0);
    final inputFill = isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9);

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 12,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.1),
            blurRadius: 30,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),

            // Header Row
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.groups_rounded,
                    color: AppTheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Party Room • Listen Together',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Sync music across up to 3 devices in real-time',
                        style: TextStyle(
                          fontSize: 12,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: subtitleColor),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // ── ROOM STATE VIEW ──────────────────────────────────────────────
            if (room != null)
              _buildActiveRoomView(room, service, status, isDark, titleColor, subtitleColor, cardBg, cardBorder)
            else
              _buildJoinOrCreateView(service, playerState, isDark, titleColor, subtitleColor, cardBg, cardBorder, inputFill),
          ],
        ),
      ),
    );
  }

  // ── Active Room View ───────────────────────────────────────────────────────
  Widget _buildActiveRoomView(
    RoomData room,
    ListenTogetherService service,
    RoomSyncStatus status,
    bool isDark,
    Color titleColor,
    Color subtitleColor,
    Color cardBg,
    Color cardBorder,
  ) {
    final isHost = service.isHost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Room Code Badge Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                cardBg,
                AppTheme.primary.withValues(alpha: 0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        isHost ? '👑 HOST' : '🎧 GUEST',
                        style: TextStyle(
                          color: isHost ? const Color(0xFFFFD600) : AppTheme.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: status == RoomSyncStatus.synced
                              ? const Color(0xFF10B981).withValues(alpha: 0.2)
                              : Colors.orange.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          status == RoomSyncStatus.synced ? '● IN SYNC' : '● CONNECTING',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: status == RoomSyncStatus.synced
                                ? const Color(0xFF10B981)
                                : Colors.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${room.connectedCount}/3 Connected',
                    style: TextStyle(fontSize: 12, color: subtitleColor),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    room.roomCode,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: AppTheme.primary),
                    tooltip: 'Copy Code',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: room.roomCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Room code copied! Share with friends 🎵'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isHost
                    ? 'Friends can enter this code to listen along in sync'
                    : 'Synced with Host: ${room.hostDeviceName}',
                style: TextStyle(fontSize: 12, color: subtitleColor),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Connected Devices List
        Text(
          'Connected Devices',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: subtitleColor),
        ),
        const SizedBox(height: 8),
        ...room.devices.values.map((dev) {
          final isThisMe = dev.deviceId == service.deviceId;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: dev.connected
                  ? (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9))
                  : (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isThisMe
                    ? AppTheme.primary.withValues(alpha: 0.3)
                    : cardBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  dev.isHost ? Icons.workspace_premium_rounded : Icons.phone_android_rounded,
                  color: dev.isHost ? const Color(0xFFFFD600) : subtitleColor,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              dev.deviceName,
                              style: TextStyle(
                                color: titleColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isThisMe) ...[
                            const SizedBox(width: 6),
                            const Text(
                              '(You)',
                              style: TextStyle(color: AppTheme.primary, fontSize: 11),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        dev.isHost ? '👑 Room Host' : (dev.connected ? '🎧 Listener • Synced' : 'Offline'),
                        style: TextStyle(
                          fontSize: 11,
                          color: dev.connected ? subtitleColor : subtitleColor.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dev.connected ? const Color(0xFF10B981) : Colors.white24,
                  ),
                ),
              ],
            ),
          );
        }),

        const SizedBox(height: 20),

        // Leave Room Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent, width: 1.2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.exit_to_app_rounded),
            label: Text(
              isHost ? 'End Party Room' : 'Leave Room',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () async {
              await service.leaveRoom();
              if (mounted) Navigator.of(context).pop();
            },
          ),
        ),
      ],
    );
  }

  // ── Join or Create View ────────────────────────────────────────────────────
  Widget _buildJoinOrCreateView(
    ListenTogetherService service,
    PlayerState playerState,
    bool isDark,
    Color titleColor,
    Color subtitleColor,
    Color cardBg,
    Color cardBorder,
    Color inputFill,
  ) {
    return Column(
      children: [
        // 1. Create Room Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                cardBg,
                AppTheme.primary.withValues(alpha: 0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.add_circle_outline_rounded, color: AppTheme.primary, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'Host a New Room',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: titleColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Create a room code and invite your friends. Your music playback will sync directly to their devices!',
                style: TextStyle(color: subtitleColor, fontSize: 12),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.bolt_rounded),
                  label: const Text(
                    'Create Room (Instant)',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                  onPressed: _isLoading
                      ? null
                      : () async {
                          setState(() {
                            _isLoading = true;
                            _error = null;
                          });
                          try {
                            await service.createRoom(
                              initialSong: widget.currentSong ?? playerState.currentSong,
                              currentPos: playerState.position.inMilliseconds / 1000.0,
                              volume: (playerState.volume * 100).round(),
                            );
                          } catch (e) {
                            setState(() => _error = e.toString());
                          } finally {
                            if (mounted) setState(() => _isLoading = false);
                          }
                        },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Divider with 'OR'
        Row(
          children: [
            Expanded(child: Divider(color: cardBorder)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'OR JOIN AN EXISTING ROOM',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: subtitleColor,
                ),
              ),
            ),
            Expanded(child: Divider(color: cardBorder)),
          ],
        ),

        const SizedBox(height: 18),

        // 2. Join Room Input Field
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                style: TextStyle(
                  color: titleColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
                decoration: InputDecoration(
                  hintText: 'e.g. ISAI-4K7B or 4K7B',
                  hintStyle: TextStyle(
                    color: subtitleColor,
                    letterSpacing: 0,
                    fontWeight: FontWeight.normal,
                  ),
                  filled: true,
                  fillColor: inputFill,
                  prefixIcon: const Icon(Icons.pin_rounded, color: AppTheme.primary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: inputFill,
                  foregroundColor: AppTheme.primary,
                  side: const BorderSide(color: AppTheme.primary, width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: _isLoading
                    ? null
                    : () async {
                        final code = _codeController.text.trim();
                        if (code.isEmpty) return;
                        setState(() {
                          _isLoading = true;
                          _error = null;
                        });
                        try {
                          await service.joinRoom(code);
                        } catch (e) {
                          setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
                        } finally {
                          if (mounted) setState(() => _isLoading = false);
                        }
                      },
                child: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                      )
                    : const Text(
                        'Join',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
