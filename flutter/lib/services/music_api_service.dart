// music_api_service.dart
// High-performance music API service for ISAI Flutter
// Directly fetches songs, metadata, and high-quality 320kbps audio streams from JioSaavn CDN

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';
import '../util/relevance_engine.dart';
import '../catalogs/latest_releases_catalog.dart';

class MusicApiService {
  static const String _apiBase = 'https://saavn-api-seven.vercel.app/api';
  final http.Client _client;

  MusicApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Search songs with query and limit
  Future<List<Song>> searchSongs(String query, {int limit = 25}) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    try {
      final uri = Uri.parse('$_apiBase/search/songs').replace(
        queryParameters: {
          'query': cleanQuery,
          'limit': limit.toString(),
        },
      );

      final response = await _client.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return [];

      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final results = (data['data']?['results'] ?? data['results']) as List? ?? [];

      final songs = results
          .whereType<Map<String, dynamic>>()
          .map(_mapToSong)
          .where((s) => s.audioUrl != null && s.audioUrl!.isNotEmpty)
          .toList();

      return RelevanceEngine.deduplicateSongs(songs);
    } catch (e) {
      debugPrint('[MusicApiService] searchSongs failed: $e');
      return [];
    }
  }

  /// Fetch trending songs for preferred languages
  Future<List<Song>> getTrending({
    List<String> preferredLanguages = const ['tamil'],
    int limit = 60,
  }) async {
    final queries = <String>[];
    for (final lang in preferredLanguages) {
      final normalized = RelevanceEngine.normalizeLanguage(lang);
      switch (normalized) {
        case 'tamil':
          queries.addAll([
            'Latest Tamil Hits 2025 2026',
            'Tamil Top Chartbusters',
            'Anirudh Ravichander Hits',
            'A R Rahman Tamil Super Hits',
            'Sai Abhyankkar Hits',
          ]);
          break;
        case 'telugu':
          queries.addAll([
            'Latest Telugu Hits 2025 2026',
            'Thaman S Telugu Hits',
            'Devi Sri Prasad Telugu Hits',
          ]);
          break;
        case 'hindi':
          queries.addAll([
            'Latest Bollywood Hindi Hits 2025',
            'Arijit Singh Super Hits',
          ]);
          break;
        case 'malayalam':
          queries.addAll([
            'Latest Malayalam Hits 2025',
            'Sushin Shyam Malayalam Hits',
          ]);
          break;
        default:
          queries.add('Latest $normalized Hits');
      }
    }

    if (queries.isEmpty) {
      queries.add('Latest Tamil Hits 2025');
    }

    final futures = queries.take(5).map((q) => searchSongs(q, limit: 15));
    final nested = await Future.wait(futures);
    final combined = nested.expand((list) => list).toList();

    // Deduplicate and filter by preferred language
    final deduped = RelevanceEngine.deduplicateSongs(combined);
    final filtered = deduped.where((s) {
      final detected = RelevanceEngine.detectSongLanguage(s);
      return preferredLanguages.any((l) =>
          RelevanceEngine.normalizeLanguage(l) == detected ||
          s.language.toLowerCase() == RelevanceEngine.normalizeLanguage(l));
    }).toList();

    final result = filtered.isNotEmpty ? filtered : deduped;
    result.sort((a, b) => b.playCount.compareTo(a.playCount));
    return result.take(limit).toList();
  }

  /// Fetch recent releases (strictly 2026 authentic latest blockbuster releases)
  Future<List<Song>> getNewReleases({
    List<String> preferredLanguages = const ['tamil'],
    int limit = 30,
  }) async {
    final queries = <String>[
      'Think Indie Paal Dabba Aeroplane',
      'OM Chapter 1 Udhiram Veezha Veera',
      'Jailer 2 Anirudh 2026',
      'Think Indie Sai Abhyankkar Radhimaa',
      'Sardar 2 ofRO Mayil Veera Sam CS',
    ];

    try {
      final futures = queries.map((q) => searchSongs(q, limit: 10));
      final nested = await Future.wait(futures);
      final combined = nested.expand((list) => list).toList();

      // Strict filter: reject anything released before 2026
      final recentSongs = combined.where((song) {
        if (RelevanceEngine.isPlaylistOrCompilation(song)) return false;
        final extractedYear = RelevanceEngine.extractReleaseYear(song);
        if (extractedYear != null && extractedYear < 2026) return false;
        if (song.year != null && song.year!.isNotEmpty) {
          final sy = int.tryParse(song.year!.trim());
          if (sy != null && sy < 2026) return false;
        }
        return true;
      }).toList();

      final allReleases = [
        ...LatestReleasesCatalog.songs,
        ...recentSongs,
      ];

      final deduped = RelevanceEngine.deduplicateSongs(allReleases);
      return deduped.take(limit).toList();
    } catch (e) {
      debugPrint('[MusicApiService] getNewReleases error: $e');
      return LatestReleasesCatalog.songs;
    }
  }

  /// Fetch songs for curated mood or genre
  Future<List<Song>> getMoodSongs(SongMood mood, {int limit = 25}) async {
    String query;
    switch (mood) {
      case SongMood.ganaFolk:
        query = 'Tamil Gaana songs marana kuthu Anthony Daasan Gana Bala';
        break;
      case SongMood.melodyRomance:
        query = 'Tamil melody songs all time hits Harris Jayaraj';
        break;
      case SongMood.partyKuthu:
        query = 'Tamil party kuthu dance hits Anirudh';
        break;
      case SongMood.introMass:
        query = 'Tamil mass intro songs hero BGM theme';
        break;
      case SongMood.sadHeartbreak:
        query = 'Tamil sad heartbreak songs Yuvan melodies';
        break;
      case SongMood.motivationInspiring:
        query = 'Tamil motivation inspiring songs AR Rahman';
        break;
      case SongMood.devotional:
        query = 'Tamil devotional songs bakthi paadalgal';
        break;
      case SongMood.general:
        query = 'Latest Tamil Hits';
        break;
    }

    return searchSongs(query, limit: limit);
  }

  /// Maps raw JSON from Saavn API mirror to Song model
  static Song _mapToSong(Map<String, dynamic> item) {
    // 1. Audio URL resolution: pick 320kbps, fallback to 160kbps, fallback to last available
    String? audioUrl;
    final downloadList = item['downloadUrl'] as List?;
    if (downloadList != null && downloadList.isNotEmpty) {
      for (final d in downloadList.reversed) {
        if (d is Map<String, dynamic>) {
          final quality = d['quality'] as String? ?? '';
          final url = d['url'] as String? ?? '';
          if (url.isNotEmpty && (quality == '320kbps' || audioUrl == null)) {
            audioUrl = url;
            if (quality == '320kbps') break;
          }
        }
      }
    }
    audioUrl ??= item['audioUrl'] as String?;

    // 2. Thumbnail URL resolution: pick 500x500, fallback to 150x150
    String thumbnailUrl = '';
    final imageList = item['image'] as List?;
    if (imageList != null && imageList.isNotEmpty) {
      for (final img in imageList.reversed) {
        if (img is Map<String, dynamic>) {
          final q = img['quality'] as String? ?? '';
          final u = img['url'] as String? ?? '';
          if (u.isNotEmpty && (q == '500x500' || thumbnailUrl.isEmpty)) {
            thumbnailUrl = u;
            if (q == '500x500') break;
          }
        }
      }
    }
    if (thumbnailUrl.isEmpty && item['image'] is String) {
      thumbnailUrl = item['image'] as String;
    }

    // 3. Artist names resolution
    String artistNames = '';
    final artistsObj = item['artists'];
    if (artistsObj is Map<String, dynamic>) {
      final primary = artistsObj['primary'] as List?;
      if (primary != null && primary.isNotEmpty) {
        artistNames = primary
            .whereType<Map<String, dynamic>>()
            .map((a) => a['name'] as String? ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ');
      }
    }
    if (artistNames.isEmpty) {
      artistNames = item['subtitle'] as String? ??
          item['channelTitle'] as String? ??
          'Tamil Artist';
    }

    // 4. Duration formatting
    final durSec = (item['duration'] as num?)?.toInt() ?? 0;
    final m = durSec ~/ 60;
    final s = durSec % 60;
    final durationFormatted =
        durSec > 0 ? '$m:${s.toString().padLeft(2, '0')}' : '3:30';

    final playCount = (item['playCount'] as num?)?.toInt() ?? 0;
    final viewFormatted =
        playCount > 0 ? '${_formatPlayCount(playCount)} plays' : null;

    final song = Song(
      videoId: item['id'] as String? ?? '',
      title: _cleanHtml(item['name'] as String? ?? item['title'] as String? ?? ''),
      channelTitle: _cleanHtml(artistNames),
      thumbnailUrl: thumbnailUrl,
      audioUrl: audioUrl,
      language: item['language'] as String? ?? '',
      durationMs: durSec * 1000,
      durationFormatted: durationFormatted,
      viewCountFormatted: viewFormatted,
      playCount: playCount,
      year: item['year'] as String?,
    );

    return song;
  }

  static String _cleanHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  static String _formatPlayCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(0)}K';
    }
    return count.toString();
  }
}

// ── Provider ─────────────────────────────────────────────────────────────────

final musicApiServiceProvider = Provider<MusicApiService>((ref) {
  return MusicApiService();
});
