// library_screen.dart
// ISAI - Library Screen (Favorites, Playlists, Recently Played, Local Device)
// 1:1 Kotlin parity with LibraryScreen.kt

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../catalogs/catalog_resolver.dart';
import '../../catalogs/editorial_playlists_catalog.dart';
import '../../models/models.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/connect_providers.dart';
import '../../theme/app_theme.dart';
import '../../util/relevance_engine.dart';
import '../../services/permission_service.dart';
import '../../widgets/add_to_playlist_dialog.dart';
import '../../widgets/equalizer_bars.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _favSearchController = TextEditingController();
  final TextEditingController _localSearchController = TextEditingController();
  bool _hasAutoScannedLocal = false;
  int _playlistSubTab = 0; // 0 = My Playlists, 1 = Curated / Public

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get textPrimary => isDark ? Colors.white : const Color(0xFF0F172A);
  Color get textSecondary => isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
  Color get cardBg => isDark ? AppTheme.surface.withValues(alpha: 0.5) : Colors.white;
  Color get cardBorder => isDark ? AppTheme.divider.withValues(alpha: 0.4) : const Color(0xFFE2E8F0);
  Color get inputBg => isDark ? AppTheme.surface : const Color(0xFFF1F5F9);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 3 && !_hasAutoScannedLocal) {
        _hasAutoScannedLocal = true;
        _autoScanIfPermitted();
      }
    });
  }

  void _autoScanIfPermitted() async {
    final granted = await PermissionService.isMediaPermissionGranted();
    if (granted && mounted) {
      ref.read(libraryProvider.notifier).scanDeviceMusic();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _favSearchController.dispose();
    _localSearchController.dispose();
    super.dispose();
  }

  void _showCreatePlaylistDialog(BuildContext context) {
    final nameController = TextEditingController();
    bool isPublic = false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? AppTheme.surface : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final fieldBg = isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9);
    final dividerColor = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('New Playlist',
              style: TextStyle(color: textPrimary, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                style: TextStyle(color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Playlist name',
                  hintStyle: TextStyle(color: textSecondary),
                  filled: true,
                  fillColor: fieldBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setDialogState(() => isPublic = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: !isPublic
                              ? AppTheme.primary.withValues(alpha: 0.15)
                              : fieldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: !isPublic ? AppTheme.primary : dividerColor,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '🔒 Private',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: !isPublic ? AppTheme.primary : textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setDialogState(() => isPublic = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: isPublic
                              ? AppTheme.secondary.withValues(alpha: 0.15)
                              : fieldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isPublic ? AppTheme.secondary : dividerColor,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '🌐 Public',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isPublic ? AppTheme.secondary : textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              child: Text('Cancel', style: TextStyle(color: textSecondary)),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Create', style: TextStyle(color: Colors.white)),
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  ref
                      .read(libraryProvider.notifier)
                      .createPlaylist(name, isPublic: isPublic);
                }
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final libraryState = ref.watch(libraryProvider);
    final currentSong = ref.watch(currentSongProvider);
    final isPlaying = ref.watch(isPlayingProvider);

    final totalSongCount = libraryState.favorites.length +
        libraryState.recentlyPlayed.length +
        libraryState.localDeviceSongs.length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Row(
          children: [
            Text(
              'Your Library',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textPrimary),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
              ),
              child: Text(
                '$totalSongCount Songs',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New Playlist',
            icon: Icon(Icons.add_rounded, color: textPrimary, size: 28),
            onPressed: () => _showCreatePlaylistDialog(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelColor: textPrimary,
          unselectedLabelColor: textSecondary,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          isScrollable: true,
          tabs: [
            Tab(text: '💖 Favorites (${libraryState.favorites.length})'),
            Tab(text: '📂 Playlists (${libraryState.playlists.length})'),
            Tab(text: '🕒 Recent (${libraryState.recentlyPlayed.length})'),
            Tab(text: '📱 Local (${libraryState.localDeviceSongs.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── 1. Favorites Tab ──────────────────────────────────────
          _buildFavoritesTab(
            favorites: libraryState.favorites,
            currentSong: currentSong,
            isPlaying: isPlaying,
          ),

          // ── 2. Playlists Tab ──────────────────────────────────────
          _buildPlaylistsTab(
            userPlaylists: libraryState.playlists,
            currentSong: currentSong,
          ),

          // ── 3. Recent History Tab ─────────────────────────────────
          _buildRecentTab(
            recentlyPlayed: libraryState.recentlyPlayed,
            currentSong: currentSong,
            isPlaying: isPlaying,
          ),

          // ── 4. Local Device Tab ───────────────────────────────────
          _buildLocalDeviceTab(
            localSongs: libraryState.localDeviceSongs,
            isScanning: libraryState.isScanningLocal,
            currentSong: currentSong,
            isPlaying: isPlaying,
          ),
        ],
      ),
    );
  }

  // ── 1. Favorites Tab Implementation ───────────────────────────────────────
  Widget _buildFavoritesTab({
    required List<Song> favorites,
    required Song? currentSong,
    required bool isPlaying,
  }) {
    final query = _favSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? favorites
        : favorites
            .where((s) =>
                s.title.toLowerCase().contains(query) ||
                s.channelTitle.toLowerCase().contains(query))
            .toList();

    return Column(
      children: [
        if (favorites.isNotEmpty) ...[
          // Search & Action Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _favSearchController,
                    style: TextStyle(color: textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search favorites...',
                      hintStyle: TextStyle(color: textSecondary),
                      prefixIcon: Icon(Icons.search_rounded, size: 20, color: textSecondary),
                      suffixIcon: _favSearchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear_rounded, size: 18, color: textSecondary),
                              onPressed: () {
                                _favSearchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: inputBg,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder, width: 0.8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder, width: 0.8),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                // Play All Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 20),
                  label: const Text('Play All',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13)),
                  onPressed: () {
                    if (filtered.isNotEmpty) {
                      ref.read(playerProvider.notifier).playQueue(filtered);
                    }
                  },
                ),
              ],
            ),
          ),
        ],

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.favorite_border_rounded, size: 64, color: textSecondary),
                      const SizedBox(height: 16),
                      Text(
                        favorites.isEmpty
                            ? 'No favorite songs yet.\nTap the heart on any song to save it here!'
                            : 'No favorites matching "$query"',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textSecondary, fontSize: 14, height: 1.5),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final song = filtered[i];
                    final isCurrent = currentSong?.videoId == song.videoId;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? AppTheme.primary.withValues(alpha: 0.12)
                            : cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCurrent
                              ? AppTheme.primary.withValues(alpha: 0.3)
                              : cardBorder,
                          width: 0.8,
                        ),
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
                              tooltip: 'Remove Favorite',
                              icon: const Icon(Icons.favorite_rounded, color: Color(0xFFFF4081), size: 20),
                              onPressed: () {
                                ref.read(libraryProvider.notifier).toggleFavorite(song);
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          ref.read(playerProvider.notifier).playSong(
                                song,
                                queue: filtered,
                                queueIndex: i,
                              );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ── 2. Playlists Tab Implementation ───────────────────────────────────────
  Widget _buildPlaylistsTab({
    required List<UserPlaylist> userPlaylists,
    required Song? currentSong,
  }) {
    final publicPlaylists = ref.watch(publicPlaylistsProvider);

    return Column(
      children: [
        // Sub-tabs: My Playlists vs Community vs Curated
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _buildSubTabButton(0, 'My (${userPlaylists.length})'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSubTabButton(1, 'Community (${publicPlaylists.length})'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSubTabButton(2, 'Curated'),
              ),
            ],
          ),
        ),

        Expanded(
          child: _playlistSubTab == 0
              ? _buildUserPlaylistsView(userPlaylists)
              : _playlistSubTab == 1
                  ? _buildCommunityPlaylistsView(publicPlaylists)
                  : _buildCuratedPlaylistsView(),
        ),
      ],
    );
  }

  Widget _buildSubTabButton(int index, String label) {
    final isSelected = _playlistSubTab == index;
    return GestureDetector(
      onTap: () => setState(() => _playlistSubTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.primary : cardBorder,
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? AppTheme.primary : textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserPlaylistsView(List<UserPlaylist> playlists) {
    if (playlists.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.playlist_play_rounded, size: 64, color: textSecondary),
            const SizedBox(height: 16),
            Text(
              'No personal playlists yet',
              style: TextStyle(fontSize: 16, color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.add_rounded, color: Colors.black),
              label: const Text('Create Playlist',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              onPressed: () => _showCreatePlaylistDialog(context),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: playlists.length,
      itemBuilder: (context, i) {
        final pl = playlists[i];
        final firstSong = pl.songs.firstOrNull;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder, width: 0.8),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: firstSong != null && firstSong.thumbnailUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                        firstSong.thumbnailUrl,
                        videoId: firstSong.videoId,
                      ),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                      child: const Icon(Icons.music_note_rounded, color: AppTheme.primary),
                    ),
            ),
            title: Text(
              pl.name,
              style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary),
            ),
            subtitle: Text(
              '${pl.songs.length} songs • ${pl.isPublic ? "🌐 Public" : "🔒 Private"}',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            trailing: PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: textSecondary),
              color: isDark ? AppTheme.surface : Colors.white,
              onSelected: (val) {
                if (val == 'delete') {
                  ref.read(libraryProvider.notifier).deletePlaylist(pl.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Deleted "${pl.name}"')),
                  );
                } else if (val == 'play' && pl.songs.isNotEmpty) {
                  ref.read(playerProvider.notifier).playQueue(pl.songs);
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'play',
                  child: Row(
                    children: [
                      const Icon(Icons.play_arrow_rounded, color: AppTheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Text('Play All', style: TextStyle(color: textPrimary)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                      SizedBox(width: 8),
                      Text('Delete Playlist', style: TextStyle(color: Colors.redAccent)),
                    ],
                  ),
                ),
              ],
            ),
            onTap: () {
              context.push(
                '/playlist',
                extra: {
                  'id': pl.id,
                  'title': pl.name,
                  'coverUrl': firstSong?.thumbnailUrl ?? '',
                  'initialSongs': pl.songs,
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCommunityPlaylistsView(List<UserPlaylist> playlists) {
    if (playlists.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.public_off_rounded, size: 64, color: textSecondary),
            const SizedBox(height: 16),
            Text(
              'No community playlists yet',
              style: TextStyle(fontSize: 16, color: textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'Create a playlist and set it to Public to share with everyone!',
              style: TextStyle(fontSize: 12, color: textSecondary.withValues(alpha: 0.8)),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: playlists.length,
      itemBuilder: (context, i) {
        final pl = playlists[i];
        final firstSong = pl.songs.firstOrNull;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder, width: 0.8),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: firstSong != null && firstSong.thumbnailUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                        firstSong.thumbnailUrl,
                        videoId: firstSong.videoId,
                      ),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      color: isDark ? AppTheme.surfaceVariant : const Color(0xFFF1F5F9),
                      child: const Icon(Icons.public_rounded, color: AppTheme.secondary),
                    ),
            ),
            title: Text(
              pl.name,
              style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary),
            ),
            subtitle: Text(
              '${pl.songs.length} songs • By ${pl.creatorName.isNotEmpty ? pl.creatorName : "Community"}',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            trailing: pl.songs.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.play_circle_fill_rounded,
                        color: AppTheme.primary, size: 32),
                    onPressed: () {
                      ref.read(playerProvider.notifier).playQueue(pl.songs);
                    },
                  )
                : null,
            onTap: () {
              context.push(
                '/playlist',
                extra: {
                  'id': pl.id,
                  'title': pl.name,
                  'coverUrl': firstSong?.thumbnailUrl ?? '',
                  'initialSongs': pl.songs,
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCuratedPlaylistsView() {
    final curated = EditorialPlaylistsCatalog.allPlaylists;

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: curated.length,
      itemBuilder: (context, i) {
        final pl = curated[i];
        final preloaded = CatalogResolver.getPreSeededSongs(pl.id, pl.title);

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder, width: 0.8),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: pl.coverUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
              ),
            ),
            title: Text(
              pl.title,
              style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary),
            ),
            subtitle: Text(
              '${pl.subtitle} • ${preloaded.isNotEmpty ? preloaded.length : 50} tracks',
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

  // ── 3. Recent History Tab Implementation ──────────────────────────────────
  Widget _buildRecentTab({
    required List<Song> recentlyPlayed,
    required Song? currentSong,
    required bool isPlaying,
  }) {
    if (recentlyPlayed.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_rounded, size: 64, color: textSecondary),
            const SizedBox(height: 16),
            Text(
              'No listening history yet.\nSongs you play will appear here automatically!',
              textAlign: TextAlign.center,
              style: TextStyle(color: textSecondary, fontSize: 14, height: 1.5),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent 20 Tracks',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textSecondary,
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 18),
                label: const Text('Play All',
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: () {
                  ref.read(playerProvider.notifier).playQueue(recentlyPlayed);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: recentlyPlayed.length,
            itemBuilder: (context, i) {
              final song = recentlyPlayed[i];
              final isCurrent = currentSong?.videoId == song.videoId;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? AppTheme.primary.withValues(alpha: 0.12)
                      : cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isCurrent
                        ? AppTheme.primary.withValues(alpha: 0.3)
                        : cardBorder,
                    width: 0.8,
                  ),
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
                    ],
                  ),
                  onTap: () {
                    ref.read(playerProvider.notifier).playSong(
                          song,
                          queue: recentlyPlayed,
                          queueIndex: i,
                        );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── 4. Local Device Tab Implementation ────────────────────────────────────
  Widget _buildLocalDeviceTab({
    required List<Song> localSongs,
    required bool isScanning,
    required Song? currentSong,
    required bool isPlaying,
  }) {
    if (isScanning) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppTheme.primary),
            const SizedBox(height: 20),
            Text(
              'Scanning Device Audio...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Looking for MP3, M4A & FLAC files in storage',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ],
        ),
      );
    }

    if (localSongs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.primary.withValues(alpha: 0.15),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: const Icon(Icons.sd_card_rounded, size: 52, color: AppTheme.primary),
              ),
              const SizedBox(height: 20),
              Text(
                'No Local Songs Found',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                'Scan and stream audio files (.mp3, .m4a, .flac) stored directly on your phone storage.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sunsetPink,
                  foregroundColor: AppTheme.deepNight,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 4,
                ),
                icon: const Icon(Icons.refresh_rounded, color: AppTheme.deepNight),
                label: const Text(
                  'Grant Permission & Scan Music',
                  style: TextStyle(color: AppTheme.deepNight, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: () async {
                  final songs = await ref.read(libraryProvider.notifier).scanDeviceMusic(forceRefresh: true);
                  if (!mounted) return;
                  if (songs.isNotEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Found ${songs.length} local audio files!')),
                    );
                  } else {
                    final granted = await PermissionService.isMediaPermissionGranted();
                    if (!mounted) return;
                    if (!granted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Audio permission is required to access device music.'),
                          action: SnackBarAction(
                            label: 'Settings',
                            onPressed: () => PermissionService.openSettings(),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      );
    }

    final query = _localSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? localSongs
        : localSongs
            .where((s) =>
                s.title.toLowerCase().contains(query) ||
                s.channelTitle.toLowerCase().contains(query))
            .toList();

    return Column(
      children: [
        // Search & Action Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _localSearchController,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search local songs...',
                    hintStyle: TextStyle(color: textSecondary, fontSize: 13),
                    prefixIcon: Icon(Icons.search_rounded, color: textSecondary, size: 20),
                    suffixIcon: _localSearchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _localSearchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: inputBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Play All Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sunsetPink,
                  foregroundColor: AppTheme.deepNight,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.play_arrow_rounded, color: AppTheme.deepNight, size: 20),
                label: const Text(
                  'Play All',
                  style: TextStyle(color: AppTheme.deepNight, fontWeight: FontWeight.bold, fontSize: 12),
                ),
                onPressed: () {
                  if (filtered.isNotEmpty) {
                    ref.read(playerProvider.notifier).playSong(
                          filtered.first,
                          queue: filtered,
                          isUserPlaylist: true,
                        );
                  }
                },
              ),
              const SizedBox(width: 6),
              // Refresh / Rescan Button
              IconButton(
                tooltip: 'Rescan Device',
                icon: Icon(Icons.refresh_rounded, color: textSecondary, size: 22),
                onPressed: () async {
                  final songs = await ref.read(libraryProvider.notifier).scanDeviceMusic(forceRefresh: true);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Updated: ${songs.length} audio files found.')),
                  );
                },
              ),
            ],
          ),
        ),

        // List of Local Songs
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off_rounded, size: 48, color: textSecondary),
                      const SizedBox(height: 12),
                      Text(
                        'No local songs matching "$query"',
                        style: TextStyle(color: textSecondary, fontSize: 14),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final song = filtered[i];
                    final isCurrent = currentSong?.videoId == song.videoId;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? AppTheme.primary.withValues(alpha: 0.12)
                            : cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCurrent
                              ? AppTheme.primary.withValues(alpha: 0.3)
                              : cardBorder,
                          width: 0.8,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2A153E), Color(0xFF140D25)],
                            ),
                            border: Border.all(
                              color: isCurrent ? AppTheme.primary : AppTheme.divider,
                              width: 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Image.asset(
                                  'assets/images/logo_128.png',
                                  width: 28,
                                  height: 28,
                                  fit: BoxFit.contain,
                                ),
                                if (isCurrent && isPlaying)
                                  Container(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    child: Center(
                                      child: EqualizerBars(
                                        isPlaying: isPlaying,
                                        activeColor: AppTheme.primary,
                                      ),
                                    ),
                                  ),
                              ],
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
                          '${song.channelTitle} • ${song.durationFormatted}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Consumer(
                              builder: (context, ref, _) {
                                final isFav = ref.watch(libraryProvider).favorites.any((s) => s.videoId == song.videoId);
                                return IconButton(
                                  icon: Icon(
                                    isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: isFav ? AppTheme.primary : textSecondary,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    ref.read(libraryProvider.notifier).toggleFavorite(song);
                                  },
                                );
                              },
                            ),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert_rounded, color: textSecondary, size: 20),
                              color: isDark ? AppTheme.surfaceVariant : Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              onSelected: (val) {
                                switch (val) {
                                  case 'play_next':
                                    ref.read(playerProvider.notifier).addNextInQueue(song);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Playing next: ${song.title}')),
                                    );
                                    break;
                                  case 'add_queue':
                                    ref.read(playerProvider.notifier).addToQueue(song);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Added to queue: ${song.title}')),
                                    );
                                    break;
                                  case 'add_playlist':
                                    AddToPlaylistDialog.show(context, song);
                                    break;
                                }
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(
                                  value: 'play_next',
                                  child: Row(
                                    children: [
                                      Icon(Icons.playlist_play_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Play Next'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'add_queue',
                                  child: Row(
                                    children: [
                                      Icon(Icons.queue_music_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Add to Queue'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'add_playlist',
                                  child: Row(
                                    children: [
                                      Icon(Icons.playlist_add_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Add to Playlist'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        onTap: () {
                          ref.read(playerProvider.notifier).playSong(
                                song,
                                queue: filtered,
                                queueIndex: i,
                                isUserPlaylist: true,
                              );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
