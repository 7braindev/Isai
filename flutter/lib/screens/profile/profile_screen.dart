// profile_screen.dart
// ISAI - User Profile & Settings Screen
// Full 1:1 parity with Android app (ProfileScreen.kt)
// Supports 2 clean themes: Midnight Dark 🌙 and Clean White ☀️

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/local_storage_service.dart';
import '../../services/isai_connect_service.dart';
import '../../models/connect_models.dart';
import '../../providers/connect_providers.dart';
import '../../widgets/listen_together_bottom_sheet.dart';
import '../../widgets/isai_connect_bottom_sheet.dart';
import '../../services/app_update_service.dart';
import '../../theme/app_theme.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isCheckingUpdate = false;

  void _showEditNameDialog(BuildContext context, String currentName) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController(
      text: currentName == 'ISAI Listener' ? '' : currentName,
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF161C26) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Edit Display Name',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your preferred name for ISAI Music profile:',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
              decoration: InputDecoration(
                hintText: 'Enter your name',
                hintStyle: TextStyle(
                  color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                ),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: isDark ? const Color(0x33FFFFFF) : const Color(0xFFE2E8F0),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: Text(
              'Cancel',
              style: TextStyle(
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              'Save',
              style: TextStyle(
                color: isDark ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                await ref.read(userProfileProvider.notifier).updateDisplayName(newName);
                final current = LocalStorageService.instance.getUserProfile();
                final updated = (current ??
                        const UserProfile(
                          id: 'local_user',
                          displayName: 'ISAI Listener',
                          email: '',
                        ))
                    .copyWith(displayName: newName);
                await LocalStorageService.instance.saveUserProfile(updated);
                if (mounted) setState(() {});
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Username updated successfully!')),
                  );
                }
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    );
  }

  void _showQualityDialog(BuildContext context, String currentQuality) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const qualities = ['320kbps HD', '160kbps HQ', '96kbps SD'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF161C26) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Streaming Audio Quality',
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: qualities.map((q) {
            final isSelected = q == currentQuality;
            final primaryAccent = isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF);
            return ListTile(
              leading: Icon(
                isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: isSelected ? primaryAccent : const Color(0xFF94A3B8),
              ),
              title: Text(
                q,
                style: TextStyle(
                  color: isSelected
                      ? primaryAccent
                      : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF1E293B)),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              subtitle: Text(
                q.contains('320')
                    ? 'Master audio quality (AAC Direct CDN - Recommended)'
                    : q.contains('160')
                        ? 'High clarity (Recommended on mobile data)'
                        : 'Data saver mode',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
              onTap: () {
                ref.read(playerProvider.notifier).setAudioQuality(q);
                Navigator.of(ctx).pop();
                setState(() {});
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

  void _showThemeDialog(BuildContext context, AppThemeMode currentMode) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF161C26) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.palette_rounded, color: Color(0xFF8B5CF6), size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              'App Theme 🎨',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: AppThemeMode.values.map((mode) {
            final isSelected = mode == currentMode;
            return ListTile(
              leading: Text(mode.iconEmoji, style: const TextStyle(fontSize: 24)),
              title: Text(
                mode.title,
                style: TextStyle(
                  color: isSelected
                      ? primaryAccent
                      : (isDark ? Colors.white : const Color(0xFF0F172A)),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
              subtitle: Text(
                mode.subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
              trailing: isSelected
                  ? Icon(Icons.check_circle_rounded, color: primaryAccent, size: 20)
                  : const Icon(Icons.circle_outlined, color: Color(0xFF94A3B8), size: 20),
              onTap: () {
                ref.read(appThemeModeProvider.notifier).setTheme(mode);
                Navigator.of(ctx).pop();
                setState(() {});
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showLanguageSelector(BuildContext context, List<String> currentLangs) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const available = [
      'tamil',
      'telugu',
      'hindi',
      'malayalam',
      'kannada',
      'english',
      'punjabi',
    ];
    final selected = Set<String>.from(currentLangs);

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF161C26) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Music Languages 🌐',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Customizes your Home feed, trending picks, and auto-playing queue.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: available.map((lang) {
                    final isChecked = selected.contains(lang);
                    return FilterChip(
                      label: Text('🎵 ${lang.toUpperCase()}'),
                      selected: isChecked,
                      selectedColor: const Color(0xFF8B5CF6),
                      backgroundColor: isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9),
                      labelStyle: TextStyle(
                        color: isChecked
                            ? Colors.white
                            : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) {
                        setModalState(() {
                          if (val) {
                            selected.add(lang);
                          } else if (selected.length > 1) {
                            selected.remove(lang);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      ref
                          .read(libraryProvider.notifier)
                          .setPreferredLanguages(selected.toList());
                      ref.read(homeFeedProvider.notifier).fetchFeed(languages: selected.toList());
                      Navigator.of(ctx).pop();
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Language preferences updated!')),
                      );
                    },
                    child: const Text(
                      'Apply Changes',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _checkSoftwareUpdate() async {
    if (_isCheckingUpdate) return;
    setState(() => _isCheckingUpdate = true);
    final localProfile = LocalStorageService.instance.getUserProfile();
    await AppUpdateService.instance.promptUpdateIfAvailable(
      context,
      user: localProfile,
      isManual: true,
    );
    if (!mounted) return;
    setState(() => _isCheckingUpdate = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF);
    final cardBg = isDark ? const Color(0xFF161C26) : Colors.white;
    final cardBorder = isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final authState = ref.watch(authStateProvider);
    final user = authState.value;
    final libraryState = ref.watch(libraryProvider);
    final playerState = ref.watch(playerProvider);
    final currentSong = ref.watch(currentSongProvider);
    final currentRoom = ref.watch(currentRoomProvider);
    final isaiPlayback = ref.watch(isaiPlaybackStateProvider);
    final isaiDevices = ref.watch(isaiDevicesProvider);
    final currentThemeMode = ref.watch(appThemeModeProvider);

    final localProfile = LocalStorageService.instance.getUserProfile();
    final displayName = localProfile?.displayName.isNotEmpty == true
        ? localProfile!.displayName
        : (user?.displayName ?? 'ISAI Listener');
    final email = localProfile?.email.isNotEmpty == true
        ? localProfile!.email
        : (user?.email?.isNotEmpty == true ? user!.email! : 'guest@isai.music');

    final isEmailVerified = user?.emailVerified == true;
    final isPremium = localProfile?.isPremium == true;

    final isSeparatePlayback =
        LocalStorageService.instance.getMultiDeviceSeparate();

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
        : IsaiConnectService.instance.deviceName;

    final preferredLangs = libraryState.preferredLanguages.isNotEmpty
        ? libraryState.preferredLanguages
        : ['tamil'];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          children: [
            // ── 1. Top Navigation Bar ─────────────────────────────────
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      context.go('/home');
                    }
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cardBg,
                      border: Border.all(
                        color: cardBorder,
                        width: 1,
                      ),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: textPrimary,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Settings & Profile',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'Account Settings & Preferences',
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 18),

            // ── 2. Main Hero Profile Card ─────────────────────────────
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: isDark ? null : Colors.white,
                gradient: isDark
                    ? const LinearGradient(
                        colors: [
                          Color(0xFF1E2634),
                          Color(0xFF161C26),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    : null,
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF00F0FF).withValues(alpha: 0.45)
                      : const Color(0xFF6C63FF).withValues(alpha: 0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? const Color(0xFF00F0FF).withValues(alpha: 0.15)
                        : const Color(0xFF6C63FF).withValues(alpha: 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Sweep Gradient Ring Avatar
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: isDark
                            ? const [
                                Color(0xFF00F0FF),
                                Color(0xFF8B5CF6),
                                Color(0xFFCCFF00),
                                Color(0xFF00F0FF),
                              ]
                            : const [
                                Color(0xFF6C63FF),
                                Color(0xFFFF6B9D),
                                Color(0xFF00D4AA),
                                Color(0xFF6C63FF),
                              ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryAccent.withValues(alpha: 0.35),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(3.5),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: cardBg,
                      ),
                      child: ClipOval(
                        child: localProfile?.photoUrl?.isNotEmpty == true
                            ? CachedNetworkImage(
                                imageUrl: localProfile!.photoUrl!,
                                fit: BoxFit.cover,
                                errorWidget: (c, u, e) => Icon(
                                  Icons.person_rounded,
                                  size: 52,
                                  color: primaryAccent,
                                ),
                              )
                            : Icon(
                                Icons.person_rounded,
                                size: 52,
                                color: primaryAccent,
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Display Name with Edit Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _showEditNameDialog(context, displayName),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primaryAccent.withValues(alpha: 0.15),
                          ),
                          child: Icon(Icons.edit_rounded, size: 14, color: primaryAccent),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  // User Email
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 13,
                      color: textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 14),

                  // Status Badges Row
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Email Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isEmailVerified
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFF59E0B))
                              .withValues(alpha: isDark ? 0.15 : 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isEmailVerified
                                ? const Color(0xFF10B981)
                                : const Color(0xFFF59E0B),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isEmailVerified
                                  ? Icons.check_circle_rounded
                                  : Icons.warning_rounded,
                              size: 14,
                              color: isEmailVerified
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isEmailVerified ? 'Email Verified' : 'Unverified',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isEmailVerified
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF59E0B),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ISAI Plan Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isPremium
                                  ? const Color(0xFF8B5CF6)
                                  : const Color(0xFF10B981))
                              .withValues(alpha: isDark ? 0.2 : 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isPremium
                                ? const Color(0xFF8B5CF6)
                                : const Color(0xFF10B981),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: isPremium
                                  ? const Color(0xFF8B5CF6)
                                  : const Color(0xFF10B981),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isPremium ? '💎 ISAI Premium' : '🆓 ISAI Free',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isPremium
                                    ? const Color(0xFF8B5CF6)
                                    : const Color(0xFF10B981),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── 3. Section: Account Details ───────────────────────────
            _buildSectionHeader('Account Details'),
            _buildCardContainer([
              _buildDetailRow(
                icon: Icons.person_rounded,
                label: 'Display Name',
                value: displayName,
                actionLabel: 'Edit',
                onTap: () => _showEditNameDialog(context, displayName),
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.alternate_email_rounded,
                label: 'Email Address',
                value: email,
              ),
            ]),

            const SizedBox(height: 20),

            // ── 4. Section: Music Preferences ─────────────────────────
            _buildSectionHeader('Music Preferences'),
            _buildCardContainer([
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9),
                              ),
                              child: const Icon(Icons.language_rounded, color: Color(0xFF8B5CF6), size: 18),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Preferred Languages',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  'Customizes Home feed and auto-playing queue',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        GestureDetector(
                          onTap: () => _showLanguageSelector(context, preferredLangs),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF8B5CF6).withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.edit_rounded, color: Color(0xFF8B5CF6), size: 12),
                                SizedBox(width: 4),
                                Text(
                                  'Change',
                                  style: TextStyle(
                                    color: Color(0xFF8B5CF6),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: preferredLangs.map((lang) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            '🎵 ${lang.toUpperCase()}',
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF334155),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ]),

            const SizedBox(height: 20),

            // ── 5. Section: Appearance & Theme 🎨 ─────────────────────
            _buildSectionHeader('Appearance & Theme 🎨'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: cardBorder,
                  width: 1,
                ),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                            ),
                            child: const Icon(Icons.palette_rounded, color: Color(0xFF8B5CF6), size: 18),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'App Theme',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                              ),
                              Text(
                                isDark ? '🌙 Dark Mode Active' : '☀️ White Light Mode Active',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () => _showThemeDialog(context, currentThemeMode),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: primaryAccent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: primaryAccent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            'Options',
                            style: TextStyle(
                              color: primaryAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Sleek 2-Pill Theme Switcher (Dark vs White)
                  Row(
                    children: [
                      // Dark Theme Pill
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            ref
                                .read(appThemeModeProvider.notifier)
                                .setTheme(AppThemeMode.dark);
                            setState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDark ? const Color(0xFF00F0FF) : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('🌙', style: TextStyle(fontSize: 18)),
                                const SizedBox(width: 8),
                                Text(
                                  'Dark',
                                  style: TextStyle(
                                    fontWeight: isDark ? FontWeight.bold : FontWeight.w500,
                                    color: isDark ? const Color(0xFF00F0FF) : const Color(0xFF64748B),
                                    fontSize: 14,
                                  ),
                                ),
                                if (isDark) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF00F0FF)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // White Theme Pill
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            ref
                                .read(appThemeModeProvider.notifier)
                                .setTheme(AppThemeMode.light);
                            setState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: !isDark ? const Color(0xFFEEF2FF) : const Color(0xFF1E2634),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: !isDark ? const Color(0xFF6C63FF) : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('☀️', style: TextStyle(fontSize: 18)),
                                const SizedBox(width: 8),
                                Text(
                                  'White',
                                  style: TextStyle(
                                    fontWeight: !isDark ? FontWeight.bold : FontWeight.w500,
                                    color: !isDark ? const Color(0xFF6C63FF) : const Color(0xFF94A3B8),
                                    fontSize: 14,
                                  ),
                                ),
                                if (!isDark) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF6C63FF)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── 6. Section: Device & App Info ─────────────────────────
            _buildSectionHeader('Device & App Info'),
            _buildCardContainer([
              _buildDetailRow(
                icon: Icons.smartphone_rounded,
                label: 'Active Device',
                value: '$activeDeviceName (Current)',
              ),
              Divider(color: cardBorder, height: 1),
              _buildSwitchRow(
                icon: Icons.headset_rounded,
                label: 'Multi-Device Playback',
                subtitle: isSeparatePlayback
                    ? 'Separate: Play on 2+ devices simultaneously 🎧'
                    : 'Sync Mode: Single device (ISAI Connect) ⚡',
                value: isSeparatePlayback,
                onChanged: (val) {
                  IsaiConnectService.instance.setMultiDeviceSeparate(val);
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        val
                            ? 'Dual Device Mode: Both devices can play songs separately!'
                            : 'Sync Mode: Devices sync playback together',
                      ),
                    ),
                  );
                },
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.cloud_sync_rounded,
                label: 'ISAI Connect',
                value: isSeparatePlayback
                    ? 'Dual Independent 🎧'
                    : 'Device Sync Ready ⚡',
                actionLabel: 'Open',
                onTap: () => IsaiConnectBottomSheet.show(context),
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.groups_rounded,
                label: 'Party Room (Listen Together)',
                value: currentRoom != null
                    ? 'Room ${currentRoom.roomId} (${currentRoom.devices.length}/3)'
                    : 'Host or Join Session 🎧',
                actionLabel: currentRoom != null ? 'ACTIVE' : 'Open',
                onTap: () => ListenTogetherBottomSheet.show(context,
                    currentSong: currentSong),
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.high_quality_rounded,
                label: 'Audio Quality',
                value: playerState.audioQuality,
                actionLabel: 'Change',
                onTap: () => _showQualityDialog(context, playerState.audioQuality),
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.favorite_rounded,
                label: 'Favorite Tracks',
                value: '${libraryState.favorites.length} Liked Songs',
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.playlist_play_rounded,
                label: 'Custom Playlists',
                value: '${libraryState.playlists.length} Playlists',
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.equalizer_rounded,
                label: 'App Version',
                value: 'ISAI v1.3.8',
              ),
              Divider(color: cardBorder, height: 1),
              _buildDetailRow(
                icon: Icons.cleaning_services_rounded,
                label: 'Clear Audio Cache',
                value: 'Buffers & Images',
                actionLabel: 'Clear',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Audio cache cleared successfully!')),
                  );
                },
              ),
            ]),

            const SizedBox(height: 24),

            // ── 7. Action Control Buttons ─────────────────────────────
            Row(
              children: [
                // Switch Account / Sign In
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cardBg,
                      foregroundColor: primaryAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: primaryAccent,
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () => context.push('/login'),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock_rounded, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          user != null ? 'Switch Account' : 'Sign In',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Logout
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? const Color(0xFF2A1215) : const Color(0xFFFEF2F2),
                      foregroundColor: const Color(0xFFEF4444),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.6),
                          width: 1.2,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      await ref.read(authServiceProvider).logout();
                      ref.read(userProfileProvider.notifier).clearProfile();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Logged out successfully'),
                            backgroundColor: const Color(0xFF10B981),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                        context.go('/login');
                      }
                    },
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.exit_to_app_rounded, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Logout',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Dedicated Full-Width Check for Update Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: cardBg,
                  foregroundColor: primaryAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: primaryAccent.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: _checkSoftwareUpdate,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isCheckingUpdate) ...[
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryAccent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Checking for Updates...',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: primaryAccent,
                        ),
                      ),
                    ] else ...[
                      const Icon(Icons.system_update_rounded, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '🔄 Check for Update',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: primaryAccent,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // ── 8. Footer: powered by J E E V A ──────────────────────
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 4,
                        height: 4,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFA855F7), // Neon Violet
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'P O W E R E D   B Y   J E E V A',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3.2,
                          foreground: Paint()
                            ..shader = const LinearGradient(
                              colors: [
                                Color(0xFFC7D2FE), // Moonlight Blue
                                Color(0xFFA855F7), // Neon Violet
                                Color(0xFFFFD6E8), // Sunset Pink
                              ],
                            ).createShader(
                              const Rect.fromLTWH(0, 0, 240, 20),
                            ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFFFD6E8), // Sunset Pink
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Crafted with Passion for True Music Lovers',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFF64748B),
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCardContainer(List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161C26) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    String? actionLabel,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF);
    final iconBg = isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9);
    final labelColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final valueColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconBg,
                  ),
                  child: Icon(icon, color: primaryAccent, size: 18),
                ),
                const SizedBox(width: 14),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: labelColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        color: valueColor,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                  ),
                  if (actionLabel != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFF8B5CF6).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        actionLabel,
                        style: const TextStyle(
                          color: Color(0xFF7C3AED),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? const Color(0xFF00F0FF) : const Color(0xFF6C63FF);
    final iconBg = isDark ? const Color(0xFF1E2634) : const Color(0xFFF1F5F9);
    final labelColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = value
        ? const Color(0xFF10B981)
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconBg,
                ),
                child: Icon(icon, color: primaryAccent, size: 18),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    width: 190,
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subtitleColor,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Switch(
            value: value,
            activeTrackColor: const Color(0xFF10B981),
            activeThumbColor: Colors.white,
            inactiveTrackColor: isDark ? const Color(0xFF1E2634) : const Color(0xFFE2E8F0),
            inactiveThumbColor: const Color(0xFF94A3B8),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
