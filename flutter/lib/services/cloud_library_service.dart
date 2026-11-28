// cloud_library_service.dart
// Full Dart parity of PlaylistService.kt & cloud synchronization from MainViewModel.kt
// Automatically synchronizes Liked Songs, Playlists, Listening History, Preferences, and Public Community Playlists to Firebase (Firestore & RTDB)

import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'local_storage_service.dart';

class CloudLibraryService {
  static const String _rtdbUrl = 'https://isai-49b51-default-rtdb.firebaseio.com';
  static CloudLibraryService? _instance;

  static CloudLibraryService get instance {
    _instance ??= CloudLibraryService._();
    return _instance!;
  }

  CloudLibraryService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final FirebaseDatabase _database;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isInitialized = false;

  final ValueNotifier<List<UserPlaylist>> publicPlaylists = ValueNotifier(const []);

  String? get currentUid => _auth.currentUser?.uid;
  String get resolvedUserId =>
      _auth.currentUser?.uid ??
      LocalStorageService.instance.getUserProfile()?.id ??
      'guest_user';

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      _database = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _rtdbUrl,
      );
    } catch (_) {
      _database = FirebaseDatabase.instance;
    }

    startListeningToPublicPlaylists();

    // Listen to Auth State to trigger full cloud synchronization
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        syncAllUserData();
      }
    });
  }

  // ── 1. Liked Songs / Favorites ──────────────────────────────────────────────

  /// Adds song to Firestore: users/{uid}/likedSongs/{videoId} and RTDB connect/{uid}/favorites
  Future<void> likeSong(Song song) async {
    final uid = currentUid;
    final vid = song.videoId.trim();
    if (vid.isEmpty) return;

    if (uid != null && uid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(uid).collection('likedSongs').doc(vid).set({
          'songId': vid,
          'videoId': vid,
          'title': song.title,
          'artist': song.channelTitle,
          'channelTitle': song.channelTitle,
          'thumbnailUrl': song.thumbnailUrl,
          'durationFormatted': song.durationFormatted,
          'durationMs': song.durationMs,
          'audioUrl': song.audioUrl ?? '',
          'language': song.language,
          'likedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[CloudLibraryService] Failed to likeSong in Firestore: $e');
      }
    }

    _syncFavoritesToRtdb();
  }

  /// Removes song from Firestore: users/{uid}/likedSongs/{videoId} and updates RTDB
  Future<void> unlikeSong(String videoId) async {
    final uid = currentUid;
    final vid = videoId.trim();
    if (vid.isEmpty) return;

    if (uid != null && uid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(uid).collection('likedSongs').doc(vid).delete();
      } catch (e) {
        debugPrint('[CloudLibraryService] Failed to unlikeSong in Firestore: $e');
      }
    }

    _syncFavoritesToRtdb();
  }

  void _syncFavoritesToRtdb() {
    try {
      final favs = LocalStorageService.instance.getFavorites();
      final clean = favs.take(50).map((s) => {
        'id': s.videoId,
        'title': s.title,
        'artist': s.channelTitle,
        'artwork': s.thumbnailUrl,
        'audioUrl': s.audioUrl ?? '',
      }).toList();
      _database.ref('connect/$resolvedUserId/favorites').set(clean).catchError((_) {});
    } catch (_) {}
  }

  Future<List<Song>> fetchCloudLikedSongs() async {
    final uid = currentUid;
    if (uid == null || uid.isEmpty) return [];
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .collection('likedSongs')
          .orderBy('likedAt', descending: true)
          .get();

      return snap.docs.map((doc) {
        final d = doc.data();
        final vid = (d['songId'] ?? d['videoId'] ?? doc.id).toString();
        return Song(
          videoId: vid,
          title: (d['title'] ?? 'Hit Song').toString(),
          channelTitle: (d['artist'] ?? d['channelTitle'] ?? 'Tamil Music').toString(),
          thumbnailUrl: (d['thumbnailUrl'] ?? '').toString(),
          audioUrl: d['audioUrl']?.toString(),
          durationFormatted: (d['durationFormatted'] ?? '3:30').toString(),
          durationMs: (d['durationMs'] as num?)?.toInt() ?? 210000,
          language: (d['language'] ?? 'tamil').toString(),
        );
      }).toList();
    } catch (e) {
      debugPrint('[CloudLibraryService] Error fetching cloud liked songs: $e');
      return [];
    }
  }

  // ── 2. Playlists ────────────────────────────────────────────────────────────

  /// Syncs playlist to Firestore users/{uid}/playlists/{playlistId} & RTDB publicPlaylists if public
  Future<void> syncPlaylist(UserPlaylist playlist) async {
    final uid = currentUid;
    final profile = LocalStorageService.instance.getUserProfile();
    final creatorName = playlist.creatorName.isNotEmpty
        ? playlist.creatorName
        : (profile?.displayName ?? 'ISAI Listener');

    if (uid != null && uid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(uid).collection('playlists').doc(playlist.id).set({
          'id': playlist.id,
          'name': playlist.name,
          'isPublic': playlist.isPublic,
          'creatorId': playlist.creatorId.isNotEmpty ? playlist.creatorId : uid,
          'creatorName': creatorName,
          'coverUrl': playlist.coverUrl ?? (playlist.songs.isNotEmpty ? playlist.songs.first.thumbnailUrl : ''),
          'songCount': playlist.songs.length,
          'songs': playlist.songs.map((s) => s.toJson()).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[CloudLibraryService] Failed to sync playlist to Firestore: $e');
      }
    }

    // Community Public Playlists in RTDB
    if (playlist.isPublic) {
      try {
        await _database.ref('publicPlaylists/${playlist.id}').set({
          'id': playlist.id,
          'name': playlist.name,
          'creatorId': playlist.creatorId.isNotEmpty ? playlist.creatorId : (uid ?? ''),
          'creatorName': creatorName,
          'createdAt': playlist.createdAt > 0 ? playlist.createdAt : DateTime.now().millisecondsSinceEpoch,
          'isPublic': true,
          'songCount': playlist.songs.length,
          'coverUrl': playlist.coverUrl ?? (playlist.songs.isNotEmpty ? playlist.songs.first.thumbnailUrl : ''),
          'songsJson': jsonEncode(playlist.songs.map((s) => s.toJson()).toList()),
        });
      } catch (e) {
        debugPrint('[CloudLibraryService] Failed to sync public playlist to RTDB: $e');
      }
    } else {
      _database.ref('publicPlaylists/${playlist.id}').remove().catchError((_) {});
    }
  }

  Future<void> deletePlaylist(String playlistId) async {
    final uid = currentUid;
    if (uid != null && uid.isNotEmpty) {
      _firestore.collection('users').doc(uid).collection('playlists').doc(playlistId).delete().catchError((_) {});
    }
    _database.ref('publicPlaylists/$playlistId').remove().catchError((_) {});
  }

  Future<List<UserPlaylist>> fetchCloudPlaylists() async {
    final uid = currentUid;
    if (uid == null || uid.isEmpty) return [];
    try {
      final snap = await _firestore.collection('users').doc(uid).collection('playlists').get();
      return snap.docs.map((doc) {
        final d = doc.data();
        final rawSongs = d['songs'] as List? ?? [];
        final songsList = rawSongs
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => Song.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        return UserPlaylist(
          id: (d['id'] ?? doc.id).toString(),
          name: (d['name'] ?? 'Playlist').toString(),
          isPublic: d['isPublic'] == true,
          creatorId: (d['creatorId'] ?? uid).toString(),
          creatorName: (d['creatorName'] ?? 'ISAI Listener').toString(),
          coverUrl: d['coverUrl']?.toString(),
          createdAt: (d['createdAt'] as num?)?.toInt() ?? 0,
          songs: songsList,
        );
      }).toList();
    } catch (e) {
      debugPrint('[CloudLibraryService] Error fetching cloud playlists: $e');
      return [];
    }
  }

  // ── 3. Listening History ────────────────────────────────────────────────────

  /// Records played song into Firestore users/{uid}/listeningHistory and RTDB connect/{uid}/recentlyPlayed
  Future<void> recordListeningHistory(Song song) async {
    final uid = currentUid;
    final vid = song.videoId.trim();
    if (vid.isEmpty) return;

    if (uid != null && uid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(uid).collection('listeningHistory').add({
          'songId': vid,
          'videoId': vid,
          'title': song.title,
          'artist': song.channelTitle,
          'channelTitle': song.channelTitle,
          'thumbnailUrl': song.thumbnailUrl,
          'durationFormatted': song.durationFormatted,
          'durationMs': song.durationMs,
          'audioUrl': song.audioUrl ?? '',
          'language': song.language,
          'playedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('[CloudLibraryService] Failed to record history in Firestore: $e');
      }
    }

    // Sync latest 20 recently played to RTDB
    try {
      final recent = LocalStorageService.instance.getRecentlyPlayed();
      final clean = recent.take(20).map((s) => {
        'id': s.videoId,
        'title': s.title,
        'artist': s.channelTitle,
        'artwork': s.thumbnailUrl,
        'audioUrl': s.audioUrl ?? '',
      }).toList();
      _database.ref('connect/$resolvedUserId/recentlyPlayed').set(clean).catchError((_) {});
    } catch (_) {}
  }

  Future<List<Song>> fetchCloudListeningHistory() async {
    final uid = currentUid;
    if (uid == null || uid.isEmpty) return [];
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .collection('listeningHistory')
          .orderBy('playedAt', descending: true)
          .limit(20)
          .get();

      return snap.docs.map((doc) {
        final d = doc.data();
        final vid = (d['songId'] ?? d['videoId'] ?? doc.id).toString();
        return Song(
          videoId: vid,
          title: (d['title'] ?? 'Hit Song').toString(),
          channelTitle: (d['artist'] ?? d['channelTitle'] ?? 'Tamil Music').toString(),
          thumbnailUrl: (d['thumbnailUrl'] ?? '').toString(),
          audioUrl: d['audioUrl']?.toString(),
          durationFormatted: (d['durationFormatted'] ?? '3:30').toString(),
          durationMs: (d['durationMs'] as num?)?.toInt() ?? 210000,
          language: (d['language'] ?? 'tamil').toString(),
        );
      }).toList();
    } catch (e) {
      debugPrint('[CloudLibraryService] Error fetching cloud history: $e');
      return [];
    }
  }

  // ── 4. Preferences & Public Community Playlists ────────────────────────────

  Future<void> syncPreferences({List<String>? preferredLanguages, bool? isMultiDeviceSeparate}) async {
    try {
      final updates = <String, dynamic>{
        'lastActive': ServerValue.timestamp,
      };
      if (preferredLanguages != null && preferredLanguages.isNotEmpty) {
        updates['preferredLanguages'] = preferredLanguages;
      }
      if (isMultiDeviceSeparate != null) {
        updates['isMultiDevicePlaybackSeparate'] = isMultiDeviceSeparate;
      }
      await _database.ref('connect/$resolvedUserId/preferences').update(updates);
    } catch (_) {}
  }

  Future<void> syncTesterStatus(String uid, bool isTester, String updateChannel) async {
    try {
      await _database.ref('users/$uid').update({
        'isTester': isTester,
        'updateChannel': updateChannel,
      });
    } catch (_) {}
  }

  void startListeningToPublicPlaylists() {
    _database.ref('publicPlaylists').limitToLast(50).onValue.listen((event) {
      if (!event.snapshot.exists || event.snapshot.value == null) {
        publicPlaylists.value = const [];
        return;
      }
      final raw = event.snapshot.value as Map<dynamic, dynamic>;
      final list = <UserPlaylist>[];
      raw.forEach((key, val) {
        if (val is Map) {
          final m = Map<String, dynamic>.from(val);
          List<Song> songs = [];
          if (m['songsJson'] != null && m['songsJson'].toString().isNotEmpty) {
            try {
              final decoded = jsonDecode(m['songsJson'].toString()) as List;
              songs = decoded
                  .whereType<Map<dynamic, dynamic>>()
                  .map((e) => Song.fromJson(Map<String, dynamic>.from(e)))
                  .toList();
            } catch (_) {}
          }
          list.add(UserPlaylist(
            id: (m['id'] ?? key).toString(),
            name: (m['name'] ?? 'Community Playlist').toString(),
            isPublic: true,
            creatorId: (m['creatorId'] ?? '').toString(),
            creatorName: (m['creatorName'] ?? 'ISAI Listener').toString(),
            createdAt: (m['createdAt'] as num?)?.toInt() ?? 0,
            coverUrl: m['coverUrl']?.toString(),
            songs: songs,
          ));
        }
      });
      publicPlaylists.value = list.reversed.toList();
    });
  }

  // ── 5. Full Account Synchronization (Login & Startup) ──────────────────────

  /// Synchronizes all user data from Firebase into local app memory
  Future<void> syncAllUserData() async {
    final uid = currentUid;
    if (uid == null || uid.isEmpty) return;

    try {
      // 1. Liked Songs: Cloud -> Local merge
      final cloudFavs = await fetchCloudLikedSongs();
      final localFavs = LocalStorageService.instance.getFavorites();
      final mergedFavs = <String, Song>{};
      for (final s in cloudFavs) {
        mergedFavs[s.videoId] = s;
      }
      for (final s in localFavs) {
        if (!mergedFavs.containsKey(s.videoId)) {
          mergedFavs[s.videoId] = s;
          likeSong(s); // Upload local song that wasn't in cloud
        }
      }
      await LocalStorageService.instance.setFavorites(mergedFavs.values.toList());

      // 2. Playlists: Cloud -> Local merge
      final cloudPlaylists = await fetchCloudPlaylists();
      final localPlaylists = LocalStorageService.instance.getPlaylists();
      final mergedPlaylists = <String, UserPlaylist>{};
      for (final p in cloudPlaylists) {
        mergedPlaylists[p.id] = p;
      }
      for (final p in localPlaylists) {
        if (!mergedPlaylists.containsKey(p.id)) {
          mergedPlaylists[p.id] = p;
          syncPlaylist(p); // Upload local playlist that wasn't in cloud
        }
      }
      await LocalStorageService.instance.saveAllPlaylists(mergedPlaylists.values.toList());

      // 3. Recently Played: Populate if local is empty
      if (localFavs.isEmpty) {
        final cloudHistory = await fetchCloudListeningHistory();
        if (cloudHistory.isNotEmpty) {
          await LocalStorageService.instance.setRecentlyPlayed(cloudHistory);
        }
      }

      // 4. Preferences sync to RTDB
      final langs = LocalStorageService.instance.getPreferredLanguages();
      final separate = LocalStorageService.instance.isMultiDevicePlaybackSeparate();
      syncPreferences(preferredLanguages: langs, isMultiDeviceSeparate: separate);
    } catch (e) {
      debugPrint('[CloudLibraryService] syncAllUserData error: $e');
    }
  }
}
