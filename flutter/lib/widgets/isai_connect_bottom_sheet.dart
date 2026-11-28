// isai_connect_bottom_sheet.dart
// Glassmorphic Modal Bottom Sheet for ISAI Connect (Multi-Device Remote Control) in ISAI

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/connect_models.dart';
import '../providers/connect_providers.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

void showIsaiConnectBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const IsaiConnectBottomSheet(),
  );
}

class IsaiConnectBottomSheet extends ConsumerWidget {
  const IsaiConnectBottomSheet({super.key});

  static void show(BuildContext context) {
    showIsaiConnectBottomSheet(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(isaiConnectServiceProvider);
    final devices = ref.watch(isaiDevicesProvider);
    final playbackState = ref.watch(isaiPlaybackStateProvider);
    final isSeparate = ref.watch(isMultiDeviceSeparateProvider);
    final playerState = ref.watch(playerProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppTheme.indigoWave : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = isDark ? AppTheme.moonlightBlue : const Color(0xFF64748B);
    final cardBg = isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9);
    final cardBorder = isDark ? AppTheme.moonlightBlue.withValues(alpha: 0.16) : const Color(0xFFE2E8F0);

    final myDeviceId = service.deviceId;
    final activeId = playbackState?.currentDeviceId.isNotEmpty == true
        ? playbackState!.currentDeviceId
        : myDeviceId;
    final isMyDeviceActive = activeId == myDeviceId;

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
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00E5FF), Color(0xFF7C4DFF)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.devices_rounded,
                    color: Colors.black,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ISAI Connect',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        service.userEmail.isNotEmpty
                            ? '⚡ Account: ${service.userEmail}'
                            : '⚡ Multi-Device Remote Control',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF00E5FF),
                          fontWeight: FontWeight.w500,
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

            const SizedBox(height: 18),

            // ── Mode Switch Card ─────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSeparate
                      ? const Color(0xFF10B981).withValues(alpha: 0.3)
                      : const Color(0xFF00E5FF).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isSeparate ? Icons.phonelink_erase_rounded : Icons.sync_alt_rounded,
                    color: isSeparate ? const Color(0xFF10B981) : const Color(0xFF00E5FF),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSeparate ? 'Separate Playback Mode' : 'Cross-Device Remote Mode',
                          style: TextStyle(
                            color: titleColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isSeparate
                              ? 'Each device plays independently'
                              : 'Control other devices like Spotify Connect',
                          style: TextStyle(
                            color: subtitleColor,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: !isSeparate,
                    activeThumbColor: const Color(0xFF00E5FF),
                    activeTrackColor: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                    onChanged: (val) {
                      service.setMultiDeviceSeparate(!val);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Active Output Section ────────────────────────────────────────
            Text(
              'Current Audio Output',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: subtitleColor,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    cardBg,
                    const Color(0xFF00E5FF).withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isMyDeviceActive ? const Color(0xFF00E5FF) : cardBorder,
                  width: isMyDeviceActive ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isMyDeviceActive
                              ? const Color(0xFF00E5FF).withValues(alpha: 0.2)
                              : (isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isMyDeviceActive ? Icons.speaker_group_rounded : Icons.laptop_chromebook_rounded,
                          color: isMyDeviceActive ? const Color(0xFF00E5FF) : subtitleColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMyDeviceActive
                                  ? '${service.deviceName} (This Device)'
                                  : (devices.firstWhere((d) => d.deviceId == activeId, orElse: () => const ConnectDevice(deviceId: '', deviceName: 'Remote Device')).deviceName),
                              style: TextStyle(
                                color: titleColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              isMyDeviceActive
                                  ? (playerState.isPlaying ? 'Playing High-Fidelity Audio' : 'Ready to Play')
                                  : 'Remote device actively playing',
                              style: TextStyle(
                                fontSize: 12,
                                color: isMyDeviceActive ? const Color(0xFF00E5FF) : subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isMyDeviceActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'ACTIVE',
                            style: TextStyle(
                              color: Color(0xFF00E5FF),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),

                  // Cross-device Remote Volume Control
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.volume_down_rounded, color: subtitleColor, size: 20),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            thumbColor: const Color(0xFF00E5FF),
                            activeTrackColor: const Color(0xFF00E5FF),
                            inactiveTrackColor: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                            trackHeight: 3,
                          ),
                          child: Slider(
                            value: playerState.volume,
                            min: 0.0,
                            max: 1.0,
                            onChanged: (vol) {
                              ref.read(playerProvider.notifier).setVolume(vol);
                              if (!isMyDeviceActive) {
                                service.sendRemoteCommand('SET_VOLUME', targetDeviceId: activeId, volume: vol);
                              }
                            },
                          ),
                        ),
                      ),
                      Icon(Icons.volume_up_rounded, color: subtitleColor, size: 20),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Other Devices List ───────────────────────────────────────────
            Text(
              'Select a Device to Listen On',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: subtitleColor,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),

            if (devices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No other devices found.\nOpen ISAI on your Web browser or tablet to connect!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: subtitleColor, fontSize: 12),
                  ),
                ),
              )
            else
              ...devices.map((dev) {
                final isCurrent = dev.deviceId == myDeviceId;
                final isDeviceActive = dev.deviceId == activeId;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: isDeviceActive
                        ? const Color(0xFF00E5FF).withValues(alpha: 0.08)
                        : (isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDeviceActive
                          ? const Color(0xFF00E5FF).withValues(alpha: 0.3)
                          : cardBorder,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: Icon(
                      dev.platform.contains('web')
                          ? Icons.laptop_rounded
                          : (dev.platform.contains('ios') ? Icons.phone_iphone_rounded : Icons.phone_android_rounded),
                      color: isDeviceActive ? const Color(0xFF00E5FF) : subtitleColor,
                      size: 22,
                    ),
                    title: Text(
                      isCurrent ? '${dev.deviceName} (This Device)' : dev.deviceName,
                      style: TextStyle(
                        color: isDeviceActive ? const Color(0xFF00E5FF) : titleColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      dev.isActive ? 'Online • Ready to stream' : 'Last seen recently',
                      style: TextStyle(
                        fontSize: 11,
                        color: dev.isActive ? const Color(0xFF10B981) : subtitleColor,
                      ),
                    ),
                    trailing: isCurrent
                        ? (isDeviceActive
                            ? const Icon(Icons.check_circle_rounded, color: Color(0xFF00E5FF), size: 18)
                            : TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF00E5FF),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                onPressed: () async {
                                  await service.transferPlaybackTo(
                                    dev,
                                    currentSong: playbackState?.toSong() ?? playerState.currentSong,
                                    pos: playbackState != null
                                        ? Duration(milliseconds: playbackState.positionMs)
                                        : playerState.position,
                                  );
                                  if (context.mounted) Navigator.of(context).pop();
                                },
                                child: const Text('Play Here', style: TextStyle(fontWeight: FontWeight.bold)),
                              ))
                        : TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF00E5FF),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            onPressed: () async {
                              await service.transferPlaybackTo(
                                dev,
                                currentSong: playerState.currentSong,
                                pos: playerState.position,
                              );
                              if (context.mounted) Navigator.of(context).pop();
                            },
                            child: const Text('Play Here', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
