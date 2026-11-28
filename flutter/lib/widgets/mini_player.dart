// mini_player.dart
// Sleek docked mini player bar floating above the navigation bar

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/home_provider.dart';
import '../providers/player_provider.dart';
import '../screens/player/player_screen.dart';
import '../theme/app_theme.dart';
import '../util/relevance_engine.dart';
import 'equalizer_bars.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerProvider);
    final song = playerState.currentSong;

    if (song == null) {
      return const SizedBox.shrink();
    }

    final isFav = ref.watch(libraryProvider.select((l) => l.favorites.any((s) => s.videoId == song.videoId)));

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppTheme.cardBackground : Colors.white;
    final borderColor = isDark
        ? AppTheme.borderAndDivider
        : const Color(0xFFE2E8F0);
    final titleColor = isDark ? AppTheme.primaryText : const Color(0xFF0F172A);
    final subtitleColor =
        isDark ? AppTheme.secondaryText : const Color(0xFF64748B);
    final iconColor = isDark ? AppTheme.secondaryText : const Color(0xFF0F172A);

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (context, anim, secAnim) => const PlayerScreen(),
            transitionsBuilder: (context, anim, secAnim, child) {
              const begin = Offset(0.0, 1.0);
              const end = Offset.zero;
              final curved =
                  CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
              return SlideTransition(
                  position: Tween(begin: begin, end: end).animate(curved),
                  child: child);
            },
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cardBg,
          gradient: isDark ? AppTheme.miniPlayerGradient : null,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.5)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Progress indicator bar at top of mini player ──────────
              LinearProgressIndicator(
                value: playerState.progressFraction,
                minHeight: 2.5,
                backgroundColor: Colors.transparent,
                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.secondaryNeonPink),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    // Album art
                    Hero(
                      tag: 'artwork_${song.videoId}',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedNetworkImage(
                          imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                            song.thumbnailUrl,
                            videoId: song.videoId,
                          ),
                          width: 46,
                          height: 46,
                          fit: BoxFit.cover,
                          errorWidget: (ctx, _, dynamic _) => Container(
                            width: 46,
                            height: 46,
                            color: isDark ? AppTheme.elevatedCard : const Color(0xFFF1F5F9),
                            child: const Icon(Icons.music_note_rounded, size: 24, color: AppTheme.primaryPurple),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Song Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            song.channelTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (playerState.isPlaying) ...[
                      const EqualizerBars(
                        isPlaying: true,
                        barCount: 3,
                        barWidth: 2.5,
                        maxHeight: 14,
                        activeColor: AppTheme.secondaryNeonPink,
                      ),
                      const SizedBox(width: 4),
                    ],

                    // Favorite Button
                    IconButton(
                      iconSize: 22,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: isFav ? AppTheme.secondaryNeonPink : subtitleColor,
                      ),
                      onPressed: () {
                        ref.read(libraryProvider.notifier).toggleFavorite(song);
                      },
                    ),

                    // Prominent ISAI Gradient Play/Pause Button
                    GestureDetector(
                      onTap: () {
                        ref.read(playerProvider.notifier).togglePlayPause();
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppTheme.playButtonGradient,
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.secondaryNeonPink.withValues(alpha: 0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: playerState.isLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  playerState.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 22,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Skip Next
                    IconButton(
                      iconSize: 24,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.skip_next_rounded, color: iconColor),
                      onPressed: () {
                        ref.read(playerProvider.notifier).playNext();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
