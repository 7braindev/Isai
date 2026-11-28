import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../catalogs/catalog_resolver.dart';
import '../../models/models.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/music_api_service.dart';
import '../../theme/app_theme.dart';

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  final String playlistId;
  final String title;
  final String subtitle;
  final String coverUrl;
  final String searchQuery;
  final List<Song>? initialSongs;

  const PlaylistDetailScreen({
    super.key,
    required this.playlistId,
    required this.title,
    this.subtitle = 'ISAI Curated Playlist',
    this.coverUrl = '',
    this.searchQuery = '',
    this.initialSongs,
  });

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  List<Song> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    // 1. Check if pre-seeded fixed 50-song catalog exists
    final preSeeded =
        CatalogResolver.getPreSeededSongs(widget.playlistId, widget.title);
    if (preSeeded.isNotEmpty) {
      if (mounted) {
        setState(() {
          _songs = preSeeded;
          _isLoading = false;
        });
      }
      return;
    }

    // 2. Check if passed initial songs
    if (widget.initialSongs != null && widget.initialSongs!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _songs = widget.initialSongs!;
          _isLoading = false;
        });
      }
      return;
    }

    // 3. Fallback: Search online API using searchQuery or title
    final q = widget.searchQuery.isNotEmpty ? widget.searchQuery : widget.title;
    try {
      final results = await MusicApiService().searchSongs(q, limit: 40);
      if (mounted) {
        setState(() {
          _songs = results;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentSong = ref.watch(currentSongProvider);
    final isPlaying = ref.watch(isPlayingProvider);
    final libraryState = ref.watch(libraryProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final buttonTonalBg = isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── App Bar with Hero Image ─────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: scaffoldBg,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 18),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.title,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.coverUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: widget.coverUrl,
                      fit: BoxFit.cover,
                      errorWidget: (c, u, e) => Container(
                        color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                        child: const Icon(Icons.music_note_rounded,
                            size: 64, color: AppTheme.primary),
                      ),
                    )
                  else
                    Container(
                      color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                      child: const Icon(Icons.music_note_rounded,
                          size: 64, color: AppTheme.primary),
                    ),
                  // Gradient overlay blending into scaffold background
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          scaffoldBg.withValues(alpha: 0.6),
                          scaffoldBg,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Metadata & Action Controls ─────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.subtitle,
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_songs.length} songs • ISAI Editorial',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      // Play All Button
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _songs.isEmpty
                              ? null
                              : () {
                                  ref
                                      .read(playerControllerProvider.notifier)
                                      .playWithQueue(_songs[0], _songs, isUserPlaylist: true);
                                },
                          icon: const Icon(Icons.play_arrow_rounded, size: 22),
                          label: const Text(
                            'Play All',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Shuffle Button
                      IconButton.filledTonal(
                        onPressed: _songs.isEmpty
                            ? null
                            : () {
                                final shuffled = List<Song>.from(_songs)
                                  ..shuffle();
                                ref
                                    .read(playerControllerProvider.notifier)
                                    .playWithQueue(shuffled[0], shuffled, isUserPlaylist: true);
                              },
                        icon: const Icon(Icons.shuffle_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: buttonTonalBg,
                          foregroundColor: textPrimary,
                          padding: const EdgeInsets.all(14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Song List ──────────────────────────────────────────────────────
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              ),
            )
          else if (_songs.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text(
                  'No songs found in this playlist',
                  style: TextStyle(color: textSecondary),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 120),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final song = _songs[index];
                    final isThisPlaying =
                        currentSong?.videoId == song.videoId && isPlaying;
                    final isFav = libraryState.favorites
                        .any((s) => s.videoId == song.videoId);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 4),
                      leading: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: isThisPlaying
                                    ? AppTheme.primary
                                    : textSecondary.withValues(alpha: 0.6),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: CachedNetworkImage(
                                imageUrl: song.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorWidget: (c, u, e) =>
                                    Container(
                                  color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                                  child: const Icon(Icons.music_note,
                                      color: AppTheme.primary),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isThisPlaying
                              ? AppTheme.primary
                              : textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        song.channelTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: isFav
                                  ? const Color(0xFFFF2D55)
                                  : textSecondary,
                              size: 20,
                            ),
                            onPressed: () {
                              ref
                                  .read(libraryProvider.notifier)
                                  .toggleFavorite(song);
                            },
                          ),
                          Text(
                            song.durationFormatted,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      onTap: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playWithQueue(song, _songs, isUserPlaylist: true);
                      },
                    );
                  },
                  childCount: _songs.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
