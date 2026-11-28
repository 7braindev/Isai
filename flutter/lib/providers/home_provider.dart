// home_provider.dart
// Manages home screen state — trending, picks, latest releases, daily mixes
// Riverpod port of MainViewModel home-related StateFlows

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../services/local_storage_service.dart';
import '../services/music_api_service.dart';
import '../services/permission_service.dart';
import '../util/relevance_engine.dart';
import '../catalogs/catalog_resolver.dart';
import '../catalogs/latest_releases_catalog.dart';
import '../services/cloud_library_service.dart';

// ── Local Library State ───────────────────────────────────────────────────────

class LibraryNotifier extends StateNotifier<LibraryState> {
  LibraryNotifier() : super(_loadInitial());

  static LibraryState _loadInitial() {
    final storage = LocalStorageService.instance;
    return LibraryState(
      favorites: storage.getFavorites(),
      recentlyPlayed: storage.getRecentlyPlayed(),
      playlists: storage.getPlaylists(),
      preferredLanguages: storage.getPreferredLanguages(),
      songPlayCounts: storage.getSongPlayCounts(),
      artistPlayCounts: storage.getArtistPlayCounts(),
      localDeviceSongs: storage.getLocalDeviceSongs(),
    );
  }

  Future<bool> toggleFavorite(Song song) async {
    final added = await LocalStorageService.instance.toggleFavorite(song);
    state = state.copyWith(
      favorites: LocalStorageService.instance.getFavorites(),
    );
    if (added) {
      CloudLibraryService.instance.likeSong(song);
    } else {
      CloudLibraryService.instance.unlikeSong(song.videoId);
    }
    return added;
  }

  bool isFavorite(String videoId) =>
      state.favorites.any((s) => s.videoId == videoId);

  Future<void> addRecentlyPlayed(Song song) async {
    await LocalStorageService.instance.addRecentlyPlayed(song);
    state = state.copyWith(
      recentlyPlayed: LocalStorageService.instance.getRecentlyPlayed(),
      songPlayCounts: LocalStorageService.instance.getSongPlayCounts(),
      artistPlayCounts: LocalStorageService.instance.getArtistPlayCounts(),
    );
    CloudLibraryService.instance.recordListeningHistory(song);
  }

  Future<void> setPreferredLanguages(List<String> langs) async {
    final normalized =
        langs.map(RelevanceEngine.normalizeLanguage).toSet().toList();
    await LocalStorageService.instance.savePreferredLanguages(normalized);
    state = state.copyWith(preferredLanguages: normalized);
    CloudLibraryService.instance.syncPreferences(preferredLanguages: normalized);
  }

  Future<UserPlaylist> createPlaylist(String name,
      {bool isPublic = false}) async {
    final profile = LocalStorageService.instance.getUserProfile();
    final playlist = await LocalStorageService.instance.createPlaylist(
      name,
      isPublic: isPublic,
      creatorId: profile?.id ?? '',
      creatorName: profile?.displayName ?? 'ISAI Listener',
    );
    state = state.copyWith(
      playlists: LocalStorageService.instance.getPlaylists(),
    );
    CloudLibraryService.instance.syncPlaylist(playlist);
    return playlist;
  }

  Future<void> addSongToPlaylist(String playlistId, Song song) async {
    await LocalStorageService.instance.addSongToPlaylist(playlistId, song);
    final updated = LocalStorageService.instance.getPlaylists();
    state = state.copyWith(
      playlists: updated,
    );
    final target = updated.firstWhere(
      (p) => p.id == playlistId,
      orElse: () => const UserPlaylist(id: '', name: ''),
    );
    if (target.id.isNotEmpty) {
      CloudLibraryService.instance.syncPlaylist(target);
    }
  }

  Future<void> removeSongFromPlaylist(
      String playlistId, String videoId) async {
    await LocalStorageService.instance
        .removeSongFromPlaylist(playlistId, videoId);
    final updated = LocalStorageService.instance.getPlaylists();
    state = state.copyWith(
      playlists: updated,
    );
    final target = updated.firstWhere(
      (p) => p.id == playlistId,
      orElse: () => const UserPlaylist(id: '', name: ''),
    );
    if (target.id.isNotEmpty) {
      CloudLibraryService.instance.syncPlaylist(target);
    }
  }

  Future<void> deletePlaylist(String playlistId) async {
    await LocalStorageService.instance.deletePlaylist(playlistId);
    state = state.copyWith(
      playlists: LocalStorageService.instance.getPlaylists(),
    );
    CloudLibraryService.instance.deletePlaylist(playlistId);
  }

  void reloadFromStorage() {
    final storage = LocalStorageService.instance;
    state = state.copyWith(
      favorites: storage.getFavorites(),
      recentlyPlayed: storage.getRecentlyPlayed(),
      playlists: storage.getPlaylists(),
      preferredLanguages: storage.getPreferredLanguages(),
    );
  }

  Future<List<Song>> scanDeviceMusic({bool forceRefresh = false}) async {
    if (state.localDeviceSongs.isNotEmpty && !forceRefresh) {
      return state.localDeviceSongs;
    }

    state = state.copyWith(isScanningLocal: true);

    try {
      final isGranted = await PermissionService.requestMediaPermission();
      if (!isGranted) {
        state = state.copyWith(isScanningLocal: false);
        return state.localDeviceSongs;
      }

      const channel = MethodChannel('com.saavn.music.isai/media_scanner');
      final result = await channel.invokeMethod<List<dynamic>>('scanDeviceAudioFiles');

      final scannedSongs = <Song>[];
      if (result != null) {
        for (final item in result) {
          if (item is Map) {
            final songMap = Map<String, dynamic>.from(item);
            scannedSongs.add(Song.fromJson(songMap));
          }
        }
      }

      await LocalStorageService.instance.saveLocalDeviceSongs(scannedSongs);

      state = state.copyWith(
        localDeviceSongs: scannedSongs,
        isScanningLocal: false,
      );

      return scannedSongs;
    } catch (e) {
      debugPrint('[LibraryNotifier] scanDeviceMusic error: $e');
      state = state.copyWith(isScanningLocal: false);
      return state.localDeviceSongs;
    }
  }

  void refresh() {
    state = _loadInitial();
  }
}

class LibraryState {
  final List<Song> favorites;
  final List<Song> recentlyPlayed;
  final List<UserPlaylist> playlists;
  final List<String> preferredLanguages;
  final Map<String, int> songPlayCounts;
  final Map<String, int> artistPlayCounts;
  final List<Song> localDeviceSongs;
  final bool isScanningLocal;

  const LibraryState({
    this.favorites = const [],
    this.recentlyPlayed = const [],
    this.playlists = const [],
    this.preferredLanguages = const ['tamil'],
    this.songPlayCounts = const {},
    this.artistPlayCounts = const {},
    this.localDeviceSongs = const [],
    this.isScanningLocal = false,
  });

  LibraryState copyWith({
    List<Song>? favorites,
    List<Song>? recentlyPlayed,
    List<UserPlaylist>? playlists,
    List<String>? preferredLanguages,
    Map<String, int>? songPlayCounts,
    Map<String, int>? artistPlayCounts,
    List<Song>? localDeviceSongs,
    bool? isScanningLocal,
  }) =>
      LibraryState(
        favorites: favorites ?? this.favorites,
        recentlyPlayed: recentlyPlayed ?? this.recentlyPlayed,
        playlists: playlists ?? this.playlists,
        preferredLanguages: preferredLanguages ?? this.preferredLanguages,
        songPlayCounts: songPlayCounts ?? this.songPlayCounts,
        artistPlayCounts: artistPlayCounts ?? this.artistPlayCounts,
        localDeviceSongs: localDeviceSongs ?? this.localDeviceSongs,
        isScanningLocal: isScanningLocal ?? this.isScanningLocal,
      );

  // Top artists based on play counts
  List<MapEntry<String, int>> get topArtists {
    final entries = artistPlayCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(10).toList();
  }
}

final libraryProvider = StateNotifierProvider<LibraryNotifier, LibraryState>(
  (ref) => LibraryNotifier(),
);

// ── Home Feed State ──────────────────────────────────────────────────────────

class HomeFeedState {
  final List<Song> trendingSongs;
  final List<Song> latestReleases;
  final List<Song> picksSongs;
  final List<Song> mostPlayedSongs;
  final List<Song> categorySongs;
  final List<Song> personalizedRecommendations;
  final List<IsaiDailyMix> dailyMixes;
  final String selectedCategory;
  final bool isLoading;
  final bool isLoadingSuggestions;
  final String? error;

  const HomeFeedState({
    this.trendingSongs = const [],
    this.latestReleases = LatestReleasesCatalog.songs,
    this.picksSongs = const [],
    this.mostPlayedSongs = const [],
    this.categorySongs = const [],
    this.personalizedRecommendations = const [],
    this.dailyMixes = const [],
    this.selectedCategory = 'All',
    this.isLoading = false,
    this.isLoadingSuggestions = false,
    this.error,
  });

  bool get hasContent =>
      trendingSongs.isNotEmpty ||
      picksSongs.isNotEmpty ||
      latestReleases.isNotEmpty;

  HomeFeedState copyWith({
    List<Song>? trendingSongs,
    List<Song>? latestReleases,
    List<Song>? picksSongs,
    List<Song>? mostPlayedSongs,
    List<Song>? categorySongs,
    List<Song>? personalizedRecommendations,
    List<IsaiDailyMix>? dailyMixes,
    String? selectedCategory,
    bool? isLoading,
    bool? isLoadingSuggestions,
    String? error,
    bool clearError = false,
  }) =>
      HomeFeedState(
        trendingSongs: trendingSongs ?? this.trendingSongs,
        latestReleases: latestReleases ?? this.latestReleases,
        picksSongs: picksSongs ?? this.picksSongs,
        mostPlayedSongs: mostPlayedSongs ?? this.mostPlayedSongs,
        categorySongs: categorySongs ?? this.categorySongs,
        personalizedRecommendations:
            personalizedRecommendations ?? this.personalizedRecommendations,
        dailyMixes: dailyMixes ?? this.dailyMixes,
        selectedCategory: selectedCategory ?? this.selectedCategory,
        isLoading: isLoading ?? this.isLoading,
        isLoadingSuggestions: isLoadingSuggestions ?? this.isLoadingSuggestions,
        error: clearError ? null : (error ?? this.error),
      );
}

class IsaiDailyMix {
  final String id;
  final String title;
  final String subtitle;
  final String coverUrl;
  final List<Song> songs;

  const IsaiDailyMix({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.songs,
  });
}

class HomeFeedNotifier extends StateNotifier<HomeFeedState> {
  final MusicApiService _api;

  HomeFeedNotifier(this._api) : super(const HomeFeedState()) {
    fetchFeed();
  }

  Future<void> fetchFeed({List<String> languages = const ['tamil']}) async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final trendingFuture = _api.getTrending(preferredLanguages: languages, limit: 40);
      final releasesFuture = _api.getNewReleases(preferredLanguages: languages, limit: 25);
      final melodyFuture = _api.getMoodSongs(SongMood.melodyRomance, limit: 15);
      final kuthuFuture = _api.getMoodSongs(SongMood.partyKuthu, limit: 15);

      final results = await Future.wait([
        trendingFuture,
        releasesFuture,
        melodyFuture,
        kuthuFuture,
      ]);

      final trending = results[0];
      final releases = results[1];
      final melodies = results[2];
      final kuthu = results[3];

      final mixes = [
        if (melodies.isNotEmpty)
          IsaiDailyMix(
            id: 'mix_melody',
            title: 'Iravu Melodies',
            subtitle: 'Harris • Sid Sriram • Rahman',
            coverUrl: melodies.first.thumbnailUrl,
            songs: melodies,
          ),
        if (kuthu.isNotEmpty)
          IsaiDailyMix(
            id: 'mix_kuthu',
            title: 'Semma Kuthu',
            subtitle: 'Anirudh • Deva • Anthony Daasan',
            coverUrl: kuthu.first.thumbnailUrl,
            songs: kuthu,
          ),
        if (trending.isNotEmpty)
          IsaiDailyMix(
            id: 'mix_trending',
            title: 'Chartbusters Mix',
            subtitle: 'Top Played Tamil Tracks',
            coverUrl: trending.first.thumbnailUrl,
            songs: trending.take(15).toList(),
          ),
      ];

      state = state.copyWith(
        trendingSongs: trending,
        categorySongs: trending,
        latestReleases: releases,
        picksSongs: trending.skip(10).take(15).toList(),
        dailyMixes: mixes,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Failed to load home feed: $e');
    }
  }

  void setLoading(bool loading) {
    state = state.copyWith(isLoading: loading);
  }

  void updateTrending(List<Song> songs) {
    final deduped = RelevanceEngine.deduplicateSongs(songs);
    state = state.copyWith(trendingSongs: deduped, categorySongs: deduped);
  }

  void updateLatestReleases(List<Song> songs) {
    final filtered = songs.where((s) {
      if (RelevanceEngine.isPlaylistOrCompilation(s)) return false;
      final y = RelevanceEngine.extractReleaseYear(s);
      if (y != null && y < 2026) return false;
      if (s.year != null && s.year!.isNotEmpty) {
        final sy = int.tryParse(s.year!.trim());
        if (sy != null && sy < 2026) return false;
      }
      return true;
    }).toList();

    final allReleases = [
      ...LatestReleasesCatalog.songs,
      ...filtered,
    ];
    state = state.copyWith(
        latestReleases: RelevanceEngine.deduplicateSongs(allReleases));
  }

  void updatePicks(List<Song> songs) {
    state = state.copyWith(picksSongs: RelevanceEngine.deduplicateSongs(songs));
  }

  void updateMostPlayed(List<Song> songs) {
    state = state.copyWith(
        mostPlayedSongs: RelevanceEngine.deduplicateSongs(songs));
  }

  void updatePersonalized(List<Song> songs, {String reason = '✨ Based on your listening'}) {
    state = state.copyWith(
        personalizedRecommendations: RelevanceEngine.deduplicateSongs(songs));
  }

  void updateDailyMixes(List<IsaiDailyMix> mixes) {
    state = state.copyWith(dailyMixes: mixes);
  }

  void setSelectedCategory(String category) {
    selectCategory(category);
  }

  Future<void> selectCategory(String category) async {
    final catClean = category.replaceAll(RegExp(r'[^\w\s]'), '').trim().toLowerCase();
    if (catClean == 'all' || catClean.isEmpty) {
      state = state.copyWith(
        selectedCategory: 'All',
        categorySongs: state.trendingSongs,
      );
      return;
    }

    SongMood mood = SongMood.general;
    if (catClean.contains('love') || catClean.contains('melody')) {
      mood = SongMood.melodyRomance;
    } else if (catClean.contains('kuthu') || catClean.contains('party')) {
      mood = SongMood.partyKuthu;
    } else if (catClean.contains('gaana') || catClean.contains('folk')) {
      mood = SongMood.ganaFolk;
    } else if (catClean.contains('mass')) {
      mood = SongMood.introMass;
    } else if (catClean.contains('sad') || catClean.contains('heartbreak')) {
      mood = SongMood.sadHeartbreak;
    } else if (catClean.contains('devotional') || catClean.contains('bhakti')) {
      mood = SongMood.devotional;
    } else if (catClean.contains('gym') || catClean.contains('workout') || catClean.contains('motivation')) {
      mood = SongMood.motivationInspiring;
    }

    // 1. Instantly resolve from pre-seeded catalogs (0ms latency)
    final catalogSongs = CatalogResolver.getSongsByMood(mood);
    final initialList = catalogSongs.isNotEmpty ? catalogSongs : state.trendingSongs;
    state = state.copyWith(
      selectedCategory: category,
      categorySongs: initialList,
      isLoadingSuggestions: true,
    );

    // 2. Fetch fresh online mood songs asynchronously and merge
    try {
      final fresh = await _api.getMoodSongs(mood, limit: 30);
      if (fresh.isNotEmpty) {
        final combined = RelevanceEngine.deduplicateSongs([...catalogSongs, ...fresh]);
        if (state.selectedCategory == category) {
          state = state.copyWith(
            categorySongs: combined,
            isLoadingSuggestions: false,
          );
        }
      } else {
        state = state.copyWith(isLoadingSuggestions: false);
      }
    } catch (_) {
      state = state.copyWith(isLoadingSuggestions: false);
    }
  }

  void setError(String error) {
    state = state.copyWith(error: error, isLoading: false);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void filterByLanguage(List<String> preferredLangs) {
    final filtered = state.trendingSongs
        .where((s) => RelevanceEngine.isSongInLanguage(s, preferredLangs))
        .toList();
    state = state.copyWith(categorySongs: filtered);
  }
}

final homeFeedProvider =
    StateNotifierProvider<HomeFeedNotifier, HomeFeedState>(
  (ref) => HomeFeedNotifier(ref.watch(musicApiServiceProvider)),
);

// ── Search State ─────────────────────────────────────────────────────────────

class SearchState {
  final String query;
  final List<Song> results;
  final List<UserPlaylist> playlistResults;
  final String languageFilter;
  final bool isSearching;
  final String? error;

  const SearchState({
    this.query = '',
    this.results = const [],
    this.playlistResults = const [],
    this.languageFilter = 'All',
    this.isSearching = false,
    this.error,
  });

  SearchState copyWith({
    String? query,
    List<Song>? results,
    List<UserPlaylist>? playlistResults,
    String? languageFilter,
    bool? isSearching,
    String? error,
    bool clearError = false,
  }) =>
      SearchState(
        query: query ?? this.query,
        results: results ?? this.results,
        playlistResults: playlistResults ?? this.playlistResults,
        languageFilter: languageFilter ?? this.languageFilter,
        isSearching: isSearching ?? this.isSearching,
        error: clearError ? null : (error ?? this.error),
      );
}

class SearchNotifier extends StateNotifier<SearchState> {
  final MusicApiService _api;

  SearchNotifier(this._api) : super(const SearchState());

  Future<void> search(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      state = const SearchState();
      return;
    }

    state = state.copyWith(query: clean, isSearching: true, clearError: true);

    try {
      final results = await _api.searchSongs(clean, limit: 30);
      state = state.copyWith(
        results: results,
        isSearching: false,
      );
    } catch (e) {
      state = state.copyWith(isSearching: false, error: 'Search failed: $e');
    }
  }

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setSearching(bool searching) {
    state = state.copyWith(isSearching: searching);
  }

  void setResults(List<Song> songs, {List<UserPlaylist> playlists = const []}) {
    state = state.copyWith(
      results: RelevanceEngine.deduplicateSongs(songs),
      playlistResults: playlists,
      isSearching: false,
      clearError: true,
    );
  }

  void setLanguageFilter(String lang) {
    state = state.copyWith(languageFilter: lang);
  }

  void setError(String error) {
    state = state.copyWith(error: error, isSearching: false);
  }

  void clearResults() {
    state = const SearchState();
  }
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>(
  (ref) => SearchNotifier(ref.watch(musicApiServiceProvider)),
);
