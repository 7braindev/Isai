// lyrics_view.dart
// Port of LyricsScreen.kt
// Full lyrics & sing-along screen for ISAI

import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';

class LyricsView extends StatelessWidget {
  final Song song;
  final VoidCallback onClose;

  const LyricsView({
    super.key,
    required this.song,
    required this.onClose,
  });

  static void show(BuildContext context, Song song) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: LyricsView(song: song, onClose: () => Navigator.of(ctx).pop()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topBg = isDark ? AppTheme.surface : const Color(0xFFFFFFFF);
    final bottomBg = isDark ? AppTheme.background : const Color(0xFFF1F5F9);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final cardBg = isDark ? AppTheme.surfaceVariant.withValues(alpha: 0.45) : Colors.white;
    final cardBorder = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [topBg, bottomBg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              // ── Header Row ──────────────────────────────────────────────
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textPrimary, size: 28),
                    onPressed: onClose,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        const Text(
                          'ISAI LYRICS',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 11,
                            letterSpacing: 2.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48), // Balance header
                ],
              ),

              const SizedBox(height: 20),

              // ── Lyrics Content Card ─────────────────────────────────────
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: cardBorder, width: 0.8),
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.secondary.withValues(alpha: 0.15),
                          ),
                          child: const Icon(
                            Icons.music_note_rounded,
                            size: 48,
                            color: AppTheme.secondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          song.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          song.channelTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.mic_rounded, color: AppTheme.primary, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Sing Along Mode',
                                style: TextStyle(
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          '♪ Sing along with the master audio track ♪\n\nEnjoy pure 320 kbps high-definition crystal clear streaming.\nDirect master vocals and pristine acoustics powered by ISAI Engine.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 15,
                            height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Audio Quality: 320 kbps (Lossless AAC)',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
