// search_screen.dart
// ISAI - Search Screen with instant search, language filter chips,
// Explore Categories grid, Quick Search chips, and Playlists / Songs tabs.
// 1:1 Kotlin parity with SearchScreen.kt

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../catalogs/catalog_resolver.dart';
import '../../catalogs/editorial_playlists_catalog.dart';
import '../../models/models.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../theme/app_theme.dart';
import '../../util/relevance_engine.dart';
import '../../widgets/add_to_playlist_dialog.dart';
import '../../widgets/equalizer_bars.dart';

class SearchCategory {
  final String title;
  final String subtitle;
  final String query;
  final List<Color> gradient;

  const SearchCategory({
    required this.title,
    required this.subtitle,
    required this.query,
    required this.gradient,
  });
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _selectedLanguage = 'All';
  int _selectedTab = 0; // 0 = Songs, 1 = Playlists

  final List<String> _languages = [
    'All',
    'Tamil',
    'Hindi',
    'English',
    'Telugu',
    'Malayalam',
    'Kannada',
  ];

  static const List<SearchCategory> _exploreCategories = [
    SearchCategory(
      title: '🔥 Trending & Viral',
      subtitle: 'Top Chartbusters',
      query: 'trending hit songs',
      gradient: [Color(0xFFE91E63), Color(0xFF9C27B0)],
    ),
    SearchCategory(
      title: '💖 Love & Romance',
      subtitle: 'Heartfelt Melodies',
      query: 'romantic love melody songs',
      gradient: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
    ),
    SearchCategory(
      title: '🌧️ Sad & Heartbreak',
      subtitle: 'Emotional & Melancholic Hits',
      query: 'sad heartbreak emotional songs',
      gradient: [Color(0xFF3B82F6), Color(0xFF1E40AF)],
    ),
    SearchCategory(
      title: '🥁 Gaana & Kuthu',
      subtitle: 'High Energy Folk Beats',
      query: 'gaana kuthu party dance songs',
      gradient: [Color(0xFFFF5722), Color(0xFFFF9800)],
    ),
    SearchCategory(
      title: '📻 90s Golden Era',
      subtitle: 'Evergreen Classics',
      query: '90s evergreen hit songs',
      gradient: [Color(0xFFA855F7), Color(0xFFEC4899)],
    ),
    SearchCategory(
      title: '💪 Gym & Workout',
      subtitle: 'Pump-up Beats & Mass BGM',
      query: 'gym workout motivational bgm beats',
      gradient: [Color(0xFF10B981), Color(0xFF06B6D4)],
    ),
  ];

  final List<String> _quickQueries = [
    '🔥 Trending',
    '💖 Love Melodies',
    '⚡ Top Hits',
    '🥁 Kuthu Beats',
    '📻 90s Golden Hits',
    '💪 Gym Workout',
    '🌧️ Rain Songs',
    '🎧 Lo-Fi Chill',
    '🪔 Devotional',
    '🎸 Acoustic Vibes',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _triggerSearch(String rawQuery) {
    var query = rawQuery.trim();
    if (_selectedLanguage != 'All' &&
        !query.toLowerCase().contains(_selectedLanguage.toLowerCase())) {
      query = '$_selectedLanguage $query';
    }
    _controller.text = rawQuery;
    ref.read(searchProvider.notifier).search(query);
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);
    final currentSong = ref.watch(currentSongProvider);
    final isPlaying = ref.watch(isPlayingProvider);
    final libraryState = ref.watch(libraryProvider);

    final isSearching = searchState.isSearching;
    final hasResults = searchState.results.isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final chipBg = isDark ? AppTheme.surfaceVariant.withValues(alpha: 0.6) : const Color(0xFFF1F5F9);
    final chipBorder = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);
    final inputFill = isDark ? AppTheme.surface : const Color(0xFFF1F5F9);
    final inputBorder = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Search Input Header ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _controller,
                style: TextStyle(color: textPrimary, fontSize: 16),
                textInputAction: TextInputAction.search,
                onSubmitted: _triggerSearch,
                decoration: InputDecoration(
                  hintText: 'Search songs, movies, artists...',
                  hintStyle: TextStyle(color: textSecondary),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear_rounded, color: textSecondary),
                          onPressed: () {
                            _controller.clear();
                            ref.read(searchProvider.notifier).clearResults();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: inputFill,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: inputBorder, width: 0.8),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: inputBorder, width: 0.8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
                onChanged: (text) {
                  setState(() {});
                },
              ),
            ),

            // ── Language Filter Pills Row ──────────────────────────────
            SizedBox(
              height: 42,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _languages.length,
                itemBuilder: (context, i) {
                  final lang = _languages[i];
                  final isSelected = lang == _selectedLanguage;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedLanguage = lang;
                      });
                      if (_controller.text.trim().isNotEmpty) {
                        _triggerSearch(_controller.text.trim());
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primary
                            : chipBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primary
                              : chipBorder,
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          lang,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? Colors.white : textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 6),

            // ── Tabs for Songs vs Playlists (Visible when query is present) ───
            if (hasResults || isSearching)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    _buildTabButton(
                      title: 'Songs (${searchState.results.length})',
                      isSelected: _selectedTab == 0,
                      onTap: () => setState(() => _selectedTab = 0),
                      textSecondary: textSecondary,
                      chipBorder: chipBorder,
                    ),
                    const SizedBox(width: 8),
                    _buildTabButton(
                      title: 'Playlists',
                      isSelected: _selectedTab == 1,
                      onTap: () => setState(() => _selectedTab = 1),
                      textSecondary: textSecondary,
                      chipBorder: chipBorder,
                    ),
                  ],
                ),
              ),

            // ── Main Content Area ──────────────────────────────────────
            Expanded(
              child: isSearching
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    )
                  : hasResults
                      ? _selectedTab == 0
                          ? _buildSongsList(
                              songs: searchState.results,
                              currentSong: currentSong,
                              isPlaying: isPlaying,
                              libraryFavorites: libraryState.favorites,
                              isDark: isDark,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            )
                          : _buildPlaylistsList(
                              searchQuery: _controller.text.trim(),
                              isDark: isDark,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            )
                      : _buildExploreView(
                          isDark: isDark,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          chipBg: chipBg,
                          chipBorder: chipBorder,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
    required Color textSecondary,
    required Color chipBorder,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.primary : chipBorder,
            width: 1,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? AppTheme.primary : textSecondary,
          ),
        ),
      ),
    );
  }

  // ── 1. Songs Result List ───────────────────────────────────────────────────
  Widget _buildSongsList({
    required List<Song> songs,
    required Song? currentSong,
    required bool isPlaying,
    required List<Song> libraryFavorites,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: songs.length,
      itemBuilder: (context, i) {
        final song = songs[i];
        final isCurrent = currentSong?.videoId == song.videoId;
        final isFav = libraryFavorites.any((s) => s.videoId == song.videoId);

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isCurrent
                ? AppTheme.primary.withValues(alpha: isDark ? 0.12 : 0.10)
                : (isDark ? AppTheme.surface.withValues(alpha: 0.5) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurrent
                  ? AppTheme.primary.withValues(alpha: 0.3)
                  : (isDark ? AppTheme.divider.withValues(alpha: 0.3) : const Color(0xFFE2E8F0)),
              width: 0.8,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                  song.thumbnailUrl,
                  videoId: song.videoId,
                ),
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorWidget: (c, u, e) => Container(
                  width: 48,
                  height: 48,
                  color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                  child: const Icon(Icons.music_note_rounded, size: 24, color: AppTheme.primary),
                ),
              ),
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                color: isCurrent ? AppTheme.primary : textPrimary,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              song.channelTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isCurrent) ...[
                  EqualizerBars(isPlaying: isPlaying),
                  const SizedBox(width: 8),
                ],
                IconButton(
                  tooltip: 'Add to Playlist',
                  icon: Icon(Icons.playlist_add_rounded,
                      color: textSecondary, size: 22),
                  onPressed: () => AddToPlaylistDialog.show(context, song),
                ),
                IconButton(
                  tooltip: 'Favorite',
                  icon: Icon(
                    isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: isFav ? const Color(0xFFFF4081) : textSecondary,
                    size: 20,
                  ),
                  onPressed: () {
                    ref.read(libraryProvider.notifier).toggleFavorite(song);
                  },
                ),
              ],
            ),
            onTap: () {
              ref.read(playerProvider.notifier).playSong(
                    song,
                    isFromSearch: true,
                  );
            },
          ),
        );
      },
    );
  }

  // ── 2. Playlists Result List ───────────────────────────────────────────────
  Widget _buildPlaylistsList({
    required String searchQuery,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final queryLower = searchQuery.toLowerCase();
    final allPlaylists = EditorialPlaylistsCatalog.allPlaylists;
    final filtered = allPlaylists.where((p) {
      if (queryLower.isEmpty) return true;
      return p.title.toLowerCase().contains(queryLower) ||
          p.subtitle.toLowerCase().contains(queryLower) ||
          p.language.toLowerCase().contains(queryLower);
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'No matching curated playlists found',
          style: TextStyle(color: textSecondary),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final pl = filtered[i];
        final preloaded = CatalogResolver.getPreSeededSongs(pl.id, pl.title);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.surface.withValues(alpha: 0.6) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppTheme.divider : const Color(0xFFE2E8F0),
              width: 0.8,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: pl.coverUrl,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
                errorWidget: (c, u, e) => Container(
                  width: 52,
                  height: 52,
                  color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                  child: const Icon(Icons.playlist_play_rounded, size: 28, color: AppTheme.primary),
                ),
              ),
            ),
            title: Text(
              pl.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textPrimary,
                fontSize: 15,
              ),
            ),
            subtitle: Text(
              '${pl.subtitle} • ${preloaded.isNotEmpty ? preloaded.length : 50} tracks',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            trailing: Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: textSecondary),
            onTap: () {
              context.push(
                '/playlist',
                extra: {
                  'id': pl.id,
                  'title': pl.title,
                  'coverUrl': pl.coverUrl,
                  'initialSongs': preloaded,
                },
              );
            },
          ),
        );
      },
    );
  }

  // ── 3. Explore Categories & Quick Queries Default View ─────────────────────
  Widget _buildExploreView({
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
    required Color chipBg,
    required Color chipBorder,
  }) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Quick Queries Horizontal Row
        Text(
          'Quick Search',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _quickQueries.length,
            itemBuilder: (context, i) {
              final tag = _quickQueries[i];
              return GestureDetector(
                onTap: () => _triggerSearch(tag.replaceAll(RegExp(r'[^\w\s]'), '').trim()),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppTheme.surface : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? AppTheme.divider : const Color(0xFFE2E8F0),
                      width: 0.8,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 24),

        // Explore Moods & Categories Grid (2 Columns)
        Text(
          'Explore Moods & Vibes',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.5,
          ),
          itemCount: _exploreCategories.length,
          itemBuilder: (context, i) {
            final cat = _exploreCategories[i];
            return GestureDetector(
              onTap: () => _triggerSearch(cat.query),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: cat.gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: cat.gradient.first.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      cat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      cat.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 24),

        // Top Artists Quick Search
        Text(
          'Popular Artists',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            'Anirudh Ravichander',
            'A.R. Rahman',
            'Harris Jayaraj',
            'Yuvan Shankar Raja',
            'Sid Sriram',
            'Sai Abhyankkar',
            'Ilaiyaraaja',
            'Santhosh Narayanan',
          ].map((artist) {
            return ActionChip(
              backgroundColor: isDark ? AppTheme.surface : Colors.white,
              side: BorderSide(
                color: isDark ? AppTheme.divider : const Color(0xFFE2E8F0),
                width: 0.8,
              ),
              avatar: const CircleAvatar(
                backgroundColor: AppTheme.primary,
                radius: 10,
                child: Icon(Icons.person_rounded, size: 12, color: Colors.white),
              ),
              label: Text(
                artist,
                style: TextStyle(
                  fontSize: 12,
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => _triggerSearch(artist),
            );
          }).toList(),
        ),
      ],
    );
  }
}
