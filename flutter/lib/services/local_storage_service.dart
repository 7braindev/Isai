// local_storage_service.dart
// Dart port of LocalMusicStorage.kt
// Uses SharedPreferences + dart:convert (JSON) — same as Gson in Kotlin

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../util/relevance_engine.dart';

class LastPlaybackSession {
  final Song song;
  final List<Song> queue;
  final int queueIndex;
  final double positionSec;
  final bool wasPlaying;
  final int timestamp;

  const LastPlaybackSession({
    required this.song,
    this.queue = const [],
    this.queueIndex = 0,
    this.positionSec = 0,
    this.wasPlaying = true,
    required this.timestamp,
  });

  factory LastPlaybackSession.fromJson(Map<String, dynamic> json) =>
      LastPlaybackSession(
        song: Song.fromJson(json['song'] as Map<String, dynamic>),
        queue: (json['queue'] as List? ?? [])
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList(),
        queueIndex: (json['queueIndex'] as num?)?.toInt() ?? 0,
        positionSec: (json['positionSec'] as num?)?.toDouble() ?? 0,
        wasPlaying: json['wasPlaying'] as bool? ?? true,
        timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'song': song.toJson(),
        'queue': queue.map((s) => s.toJson()).toList(),
        'queueIndex': queueIndex,
        'positionSec': positionSec,
        'wasPlaying': wasPlaying,
        'timestamp': timestamp,
      };
}

// Key constants (matching Kotlin exactly for data migration compatibility)
class _Keys {
  static const favorites = 'isai_fav_songs';
  static const playlists = 'isai_user_playlists';
  static const recentlyPlayed = 'isai_recent_20_songs';
  static const userProfile = 'isai_user_profile';
  static const multiDeviceSeparate = 'isai_multi_device_separate';
  static const songPlayCounts = 'isai_song_play_counts';
  static const artistPlayCounts = 'isai_artist_play_counts';
  static const appTheme = 'isai_app_theme_mode';
  static const lastPlaybackSession = 'isai_last_playback_session';
  static const preferredLanguages = 'isai_preferred_languages';
  static const localDeviceSongs = 'isai_local_device_songs';
}

class LocalStorageService {
  LocalStorageService._();
  static final LocalStorageService instance = LocalStorageService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  SharedPreferences get _p {
    assert(_prefs != null, 'LocalStorageService.init() must be called first');
    return _prefs!;
  }

  // ── User Profile ────────────────────────────────────────────────────────────

  UserProfile? getUserProfile() {
    final json = _p.getString(_Keys.userProfile);
    if (json == null || json.isEmpty) return null;
    try {
      return UserProfile.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    await _p.setString(_Keys.userProfile, jsonEncode(profile.toJson()));
  }

  Future<void> clearUserProfile() async {
    await _p.remove(_Keys.userProfile);
  }

  // ── Preferred Languages ─────────────────────────────────────────────────────

  List<String> getPreferredLanguages() {
    final json = _p.getString(_Keys.preferredLanguages);
    if (json == null || json.isEmpty) return ['tamil'];
    try {
      final list = jsonDecode(json) as List;
      return list.cast<String>().map(RelevanceEngine.normalizeLanguage).toList();
    } catch (_) {
      return ['tamil'];
    }
  }

  Future<void> savePreferredLanguages(List<String> langs) async {
    await _p.setString(_Keys.preferredLanguages, jsonEncode(langs));
  }

  // ── Favorites ───────────────────────────────────────────────────────────────

  List<Song> getFavorites() {
    final json = _p.getString(_Keys.favorites);
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json) as List;
      return list.map((e) => Song.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setFavorites(List<Song> songs) async {
    await _p.setString(_Keys.favorites, jsonEncode(songs.map((s) => s.toJson()).toList()));
  }

  bool isFavorite(String videoId) {
    final vid = videoId.trim();
    if (vid.isEmpty) return false;
    return getFavorites().any((s) => s.videoId.trim() == vid);
  }

  Future<bool> toggleFavorite(Song song) async {
    final vid = song.videoId.trim();
    if (vid.isEmpty) return false;
    final current = getFavorites();
    final idx = current.indexWhere((s) => s.videoId.trim() == vid);
    if (idx >= 0) {
      current.removeAt(idx);
    } else {
      current.insert(0, song);
    }
    await setFavorites(current);
    return idx < 0; // true = added, false = removed
  }

  // ── Recently Played ─────────────────────────────────────────────────────────

  List<Song> getRecentlyPlayed() {
    final json = _p.getString(_Keys.recentlyPlayed);
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json) as List;
      return list.map((e) => Song.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addRecentlyPlayed(Song song) async {
    await recordSongPlay(song);
    final current = getRecentlyPlayed();
    current.removeWhere((s) => s.videoId == song.videoId);
    current.insert(0, song);
    final trimmed = current.take(20).toList();
    await _p.setString(
        _Keys.recentlyPlayed, jsonEncode(trimmed.map((s) => s.toJson()).toList()));
  }

  Future<void> setRecentlyPlayed(List<Song> songs) async {
    final trimmed = songs.take(20).toList();
    await _p.setString(
        _Keys.recentlyPlayed, jsonEncode(trimmed.map((s) => s.toJson()).toList()));
  }

  // ── Play Count Tracking ──────────────────────────────────────────────────────

  Map<String, int> getSongPlayCounts() {
    final json = _p.getString(_Keys.songPlayCounts);
    if (json == null || json.isEmpty) return {};
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Map<String, int> getArtistPlayCounts() {
    final json = _p.getString(_Keys.artistPlayCounts);
    if (json == null || json.isEmpty) return {};
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<void> recordSongPlay(Song song) async {
    final vid = song.videoId.trim();
    if (vid.isEmpty) return;

    final counts = getSongPlayCounts();
    counts[vid] = (counts[vid] ?? 0) + 1;
    await _p.setString(_Keys.songPlayCounts, jsonEncode(counts));

    final cleanArtist = song.channelTitle
        .replaceAll(' - Topic', '')
        .replaceAll(' Official', '')
        .split('•')
        .first
        .split(',')
        .first
        .split('&')
        .first
        .trim();

    if (cleanArtist.isNotEmpty &&
        cleanArtist != 'Tamil Artist' &&
        cleanArtist != 'Tamil Music') {
      final artCounts = getArtistPlayCounts();
      artCounts[cleanArtist] = (artCounts[cleanArtist] ?? 0) + 1;
      await _p.setString(_Keys.artistPlayCounts, jsonEncode(artCounts));
    }
  }

  // ── Playlists ───────────────────────────────────────────────────────────────

  List<UserPlaylist> getPlaylists() {
    final json = _p.getString(_Keys.playlists);
    if (json == null || json.isEmpty) return [];
    try {
      final list = jsonDecode(json) as List;
      return list.map((e) => UserPlaylist.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAllPlaylists(List<UserPlaylist> playlists) async {
    await _p.setString(_Keys.playlists,
        jsonEncode(playlists.map((p) => p.toJson()).toList()));
  }

  Future<void> _savePlaylists(List<UserPlaylist> playlists) async {
    await saveAllPlaylists(playlists);
  }

  Future<UserPlaylist> createPlaylist(
    String name, {
    bool isPublic = false,
    String creatorId = '',
    String creatorName = '',
  }) async {
    final newPlaylist = UserPlaylist(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      isPublic: isPublic,
      creatorId: creatorId,
      creatorName: creatorName,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final current = getPlaylists();
    current.insert(0, newPlaylist);
    await _savePlaylists(current);
    return newPlaylist;
  }

  Future<void> addSongToPlaylist(String playlistId, Song song) async {
    final current = getPlaylists().map((pl) {
      if (pl.id == playlistId) {
        if (pl.songs.none((s) => s.videoId == song.videoId)) {
          return UserPlaylist(
            id: pl.id,
            name: pl.name,
            songs: [...pl.songs, song],
            isPublic: pl.isPublic,
            creatorId: pl.creatorId,
            coverUrl: pl.coverUrl,
          );
        }
      }
      return pl;
    }).toList();
    await _savePlaylists(current);
  }

  Future<void> removeSongFromPlaylist(String playlistId, String videoId) async {
    final current = getPlaylists().map((pl) {
      if (pl.id == playlistId) {
        return UserPlaylist(
          id: pl.id,
          name: pl.name,
          songs: pl.songs.where((s) => s.videoId != videoId).toList(),
          isPublic: pl.isPublic,
          creatorId: pl.creatorId,
          coverUrl: pl.coverUrl,
        );
      }
      return pl;
    }).toList();
    await _savePlaylists(current);
  }

  Future<void> deletePlaylist(String playlistId) async {
    final current = getPlaylists().where((pl) => pl.id != playlistId).toList();
    await _savePlaylists(current);
  }

  // ── Last Playback Session ────────────────────────────────────────────────────

  LastPlaybackSession? getLastPlaybackSession() {
    final json = _p.getString(_Keys.lastPlaybackSession);
    if (json == null || json.isEmpty) return null;
    try {
      return LastPlaybackSession.fromJson(
          jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> savePlaybackSession({
    required Song song,
    required List<Song> queue,
    required int queueIndex,
    required double positionSec,
    required bool wasPlaying,
  }) async {
    final session = LastPlaybackSession(
      song: song,
      queue: queue.take(50).toList(),
      queueIndex: queueIndex.clamp(0, queue.length),
      positionSec: positionSec.clamp(0, double.infinity),
      wasPlaying: wasPlaying,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    await _p.setString(
        _Keys.lastPlaybackSession, jsonEncode(session.toJson()));
  }

  // ── Multi-Device ─────────────────────────────────────────────────────────────

  bool getMultiDeviceSeparate() => _p.getBool(_Keys.multiDeviceSeparate) ?? false;
  bool isMultiDevicePlaybackSeparate() => getMultiDeviceSeparate();

  Future<void> setMultiDeviceSeparate(bool enabled) async {
    await _p.setBool(_Keys.multiDeviceSeparate, enabled);
  }
  Future<void> setMultiDevicePlaybackSeparate(bool enabled) => setMultiDeviceSeparate(enabled);

  // ── Theme ────────────────────────────────────────────────────────────────────

  String getAppTheme() => _p.getString(_Keys.appTheme) ?? 'DARK';

  Future<void> setAppTheme(String mode) async {
    await _p.setString(_Keys.appTheme, mode);
  }

  // ── Local Device Songs ────────────────────────────────────────────────────────

  List<Song> getLocalDeviceSongs() {
    final raw = _p.getString(_Keys.localDeviceSongs);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Song.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLocalDeviceSongs(List<Song> songs) async {
    final jsonStr = jsonEncode(songs.map((s) => s.toJson()).toList());
    await _p.setString(_Keys.localDeviceSongs, jsonStr);
  }

}
