// player_provider.dart
// Dart port of YouTubePlayerController.kt
// Uses just_audio + just_audio_background for background playback

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:audio_session/audio_session.dart';
import '../models/models.dart';
import '../services/local_storage_service.dart';
import '../services/listen_together_service.dart';
import '../services/isai_connect_service.dart';
import '../services/music_api_service.dart';
import '../services/cloud_library_service.dart';
import '../util/relevance_engine.dart';
import '../catalogs/catalog_resolver.dart';

// ── Player State ─────────────────────────────────────────────────────────────

class PlayerState {
  final Song? currentSong;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;
  final List<Song> queue;
  final int queueIndex;
  final bool showFullPlayer;
  final bool isShuffle;
  final LoopMode loopMode;
  final double volume; // 0.0 - 1.0
  final double speed; // 0.5 - 2.0
  final String audioQuality; // e.g. "320kbps HD"
  final int? sleepTimerMinutes;
  final String? error;

  const PlayerState({
    this.currentSong,
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.queue = const [],
    this.queueIndex = 0,
    this.showFullPlayer = false,
    this.isShuffle = false,
    this.loopMode = LoopMode.off,
    this.volume = 1.0,
    this.speed = 1.0,
    this.audioQuality = '320kbps HD',
    this.sleepTimerMinutes,
    this.error,
  });

  PlayerState copyWith({
    Song? currentSong,
    bool? isPlaying,
    bool? isLoading,
    Duration? position,
    Duration? duration,
    List<Song>? queue,
    int? queueIndex,
    bool? showFullPlayer,
    bool? isShuffle,
    LoopMode? loopMode,
    double? volume,
    double? speed,
    String? audioQuality,
    int? sleepTimerMinutes,
    bool clearSleepTimer = false,
    String? error,
    bool clearSong = false,
    bool clearError = false,
  }) =>
      PlayerState(
        currentSong: clearSong ? null : (currentSong ?? this.currentSong),
        isPlaying: isPlaying ?? this.isPlaying,
        isLoading: isLoading ?? this.isLoading,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        queue: queue ?? this.queue,
        queueIndex: queueIndex ?? this.queueIndex,
        showFullPlayer: showFullPlayer ?? this.showFullPlayer,
        isShuffle: isShuffle ?? this.isShuffle,
        loopMode: loopMode ?? this.loopMode,
        volume: volume ?? this.volume,
        speed: speed ?? this.speed,
        audioQuality: audioQuality ?? this.audioQuality,
        sleepTimerMinutes: clearSleepTimer
            ? null
            : (sleepTimerMinutes ?? this.sleepTimerMinutes),
        error: clearError ? null : (error ?? this.error),
      );

  double get progressFraction {
    if (duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  String get formattedPosition => _formatDuration(position);
  String get formattedDuration => _formatDuration(duration);

  static String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ── Player Notifier ───────────────────────────────────────────────────────────

class PlayerNotifier extends StateNotifier<PlayerState> {
  final AudioPlayer _player;
  final MusicApiService? _api;
  Timer? _sleepTimer;
  bool _isAutoAdvancing = false;
  String? _lastCompletedSongId;
  DateTime? _lastCompletedTime;
  int _moodSuggestionGen = 0;

  // Callbacks (set by app provider)
  void Function(Song)? onSongStarted;
  void Function()? onQueueExhausted;

  PlayerNotifier(this._player, [this._api]) : super(const PlayerState()) {
    _init();
  }

  Future<void> _init() async {
    // Configure audio session for music
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    // Player state subscriptions
    _player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        _handlePlaybackComplete();
      } else if (!ps.playing &&
          state.duration > const Duration(seconds: 2) &&
          state.position >= state.duration - const Duration(milliseconds: 650)) {
        // Fallback for HTML5 audio where stream stops/pauses right at the end without 'ended' event
        _handlePlaybackComplete();
      }
      state = state.copyWith(
        isPlaying: ps.playing && ps.processingState != ProcessingState.completed,
        isLoading: ps.processingState == ProcessingState.loading ||
            ps.processingState == ProcessingState.buffering,
      );
    });

    _player.positionStream.listen((pos) {
      state = state.copyWith(position: pos);

      // Web & stream completion fallback:
      // In web browsers (Chrome/Safari), CDN media streams often reach the end of buffer
      // without firing an explicit HTML5 'ended' event. Check position against duration:
      final dur = state.duration;
      if (dur > const Duration(seconds: 2) && pos >= dur - const Duration(milliseconds: 400)) {
        if (!_isAutoAdvancing && (state.isPlaying || _player.playing)) {
          _handlePlaybackComplete();
        }
      }
    });

    _player.durationStream.listen((dur) {
      if (dur != null) {
        state = state.copyWith(duration: dur);
      }
    });

    _player.volumeStream.listen((vol) {
      state = state.copyWith(volume: vol);
    });
  }

  // ── Playback ──────────────────────────────────────────────────────────────

  List<Song> _buildSmartMoodQueue(
    Song song,
    SongMood mood, {
    List<Song> existingQueue = const [],
    String language = 'tamil',
  }) {
    final catalogPool = CatalogResolver.getSongsByMood(mood);
    final sameMoodFromQueue = mood == SongMood.general
        ? existingQueue
        : existingQueue.where((s) => RelevanceEngine.detectSongMood(s) == mood);
    final candidatePool = RelevanceEngine.deduplicateSongs([
      ...sameMoodFromQueue,
      ...catalogPool,
    ]);

    var relevantUpcoming = RelevanceEngine.buildRelevantQueue(
      song,
      candidatePool,
      preferredLanguages: [language],
      maxItems: 40,
      sessionSeed: song,
    );

    // Fallback if strict language filtering eliminated catalog songs
    if (relevantUpcoming.isEmpty && candidatePool.isNotEmpty) {
      relevantUpcoming = RelevanceEngine.buildRelevantQueue(
        song,
        candidatePool,
        preferredLanguages: [language, 'tamil'],
        maxItems: 40,
        sessionSeed: song,
      );
    }

    return [
      song,
      ...relevantUpcoming.where((s) => s.videoId != song.videoId),
    ];
  }

  Future<void> _loadMoodSuggestionsAsync(
    Song song,
    SongMood mood,
    String language,
  ) async {
    final currentGen = ++_moodSuggestionGen;
    final api = _api;
    if (api == null) return;

    try {
      final List<String> queries = [];
      final primaryArtist = RelevanceEngine.extractPrimaryArtist(song.channelTitle);
      final artistPrefix = primaryArtist.isNotEmpty ? '$primaryArtist ' : '';

      switch (mood) {
        case SongMood.melodyRomance:
          queries.add('$language romantic love melody songs');
          if (artistPrefix.isNotEmpty) queries.add('$artistPrefix $language love melodies');
          break;
        case SongMood.partyKuthu:
          queries.add('$language party dance kuthu songs');
          if (artistPrefix.isNotEmpty) queries.add('$artistPrefix $language fast beat songs');
          break;
        case SongMood.ganaFolk:
          queries.add('$language gana songs folk hits');
          break;
        case SongMood.sadHeartbreak:
          queries.add('$language sad breakup emotional melody songs');
          if (artistPrefix.isNotEmpty) queries.add('$artistPrefix $language sad songs');
          break;
        case SongMood.introMass:
          queries.add('$language mass hero intro bgm action songs');
          if (artistPrefix.isNotEmpty) queries.add('$artistPrefix $language mass songs');
          break;
        case SongMood.motivationInspiring:
          queries.add('$language motivational inspiring songs');
          break;
        case SongMood.devotional:
          queries.add('$language devotional bakthi songs');
          break;
        case SongMood.general:
          if (artistPrefix.isNotEmpty) {
            queries.add('$artistPrefix $language hit songs');
          } else {
            queries.add('$language top trending hit songs');
          }
          break;
      }

      final futures = queries.take(2).map((q) => api.searchSongs(q, limit: 15));
      final results = await Future.wait(futures);
      final fetched = results.expand((l) => l).toList();

      if (currentGen != _moodSuggestionGen) return; // Discard stale request
      if (state.currentSong?.videoId != song.videoId) return;

      if (fetched.isNotEmpty) {
        final currentQueue = state.queue;
        final currentSong = state.currentSong;

        final filteredFetched = fetched.where((s) =>
          s.videoId != song.videoId &&
          !currentQueue.any((q) => q.videoId == s.videoId) &&
          !RelevanceEngine.isPlaylistOrCompilation(s) &&
          !RelevanceEngine.isSameSongOrDuplicate(song, s) &&
          RelevanceEngine.isSongInLanguage(s, [language])
        ).toList();

        if (filteredFetched.isNotEmpty && currentSong != null) {
          final scored = RelevanceEngine.buildRelevantQueue(
            currentSong,
            filteredFetched,
            preferredLanguages: [language],
            maxItems: 25,
            sessionSeed: currentSong,
          );

          if (scored.isNotEmpty && currentGen == _moodSuggestionGen && state.currentSong?.videoId == song.videoId) {
            final newQueue = RelevanceEngine.deduplicateSongs([
              ...state.queue,
              ...scored,
            ]);
            state = state.copyWith(queue: newQueue);
          }
        }
      }
    } catch (e) {
      debugPrint('[PlayerNotifier] _loadMoodSuggestionsAsync error: $e');
    }
  }

  Future<void> playSong(
    Song song, {
    List<Song> queue = const [],
    int queueIndex = 0,
    bool openFullPlayer = true,
    double startPositionSec = 0,
    bool autoPlay = true,
    bool isUserPlaylist = false,
    bool isFromSearch = false,
    bool isGuestSync = false,
  }) async {
    // 1. In Party Room, only the Host can initiate new songs
    if (ListenTogetherService.instance.isInRoom && !ListenTogetherService.instance.isHost && !isGuestSync) {
      final hostName = ListenTogetherService.instance.currentRoom.value?.hostDeviceName ?? 'Host';
      state = state.copyWith(error: '👑 Only Room Host ($hostName) can change songs');
      if (openFullPlayer) {
        state = state.copyWith(showFullPlayer: true);
      }
      return;
    }

    // 2. Resolve audio URL if missing or empty
    String? audioUrl = song.audioUrl;
    Song effectiveSong = song;

    if (audioUrl == null || audioUrl.isEmpty) {
      state = state.copyWith(isLoading: true, currentSong: song);
      // Try resolving directly from local catalogs first
      final catalogMatch = CatalogResolver.findSongInAllCatalogs(song.videoId, title: song.title);
      if (catalogMatch?.audioUrl != null && catalogMatch!.audioUrl!.isNotEmpty) {
        audioUrl = catalogMatch.audioUrl;
        effectiveSong = song.copyWith(audioUrl: audioUrl);
      } else {
        try {
          final query = '${song.title} ${song.channelTitle}'.trim();
          final searchResults = await (_api?.searchSongs(query, limit: 5) ?? Future.value([]));
          final matched = searchResults.firstWhere(
            (s) => s.videoId == song.videoId || (s.audioUrl != null && s.audioUrl!.isNotEmpty),
            orElse: () => searchResults.isNotEmpty ? searchResults.first : song,
          );
          if (matched.audioUrl != null && matched.audioUrl!.isNotEmpty) {
            audioUrl = matched.audioUrl;
            effectiveSong = song.copyWith(audioUrl: audioUrl);
          } else if (searchResults.isNotEmpty &&
              searchResults.first.audioUrl != null &&
              searchResults.first.audioUrl!.isNotEmpty) {
            audioUrl = searchResults.first.audioUrl;
            effectiveSong = song.copyWith(audioUrl: audioUrl);
          }
        } catch (e) {
          debugPrint('[PlayerNotifier] Fallback audioUrl search failed: $e');
        }
      }
    }

    if (audioUrl == null || audioUrl.isEmpty) {
      debugPrint('[PlayerNotifier] No audio URL for: ${song.title}');
      if (_isAutoAdvancing || !openFullPlayer) {
        // Automatically skip ahead so auto-play queue never halts on a missing link
        Future.microtask(() => playNext());
      } else {
        state = state.copyWith(isLoading: false, error: 'No audio URL for: ${song.title}');
      }
      return;
    }

    final songMood = RelevanceEngine.detectSongMood(effectiveSong);
    final detectedLang = RelevanceEngine.detectSongLanguage(effectiveSong);
    final songLang = detectedLang.isNotEmpty ? detectedLang : 'tamil';

    List<Song> effectiveQueue;
    int effectiveIdx;

    if (isUserPlaylist) {
      effectiveQueue = queue.isNotEmpty ? queue : [effectiveSong];
      effectiveIdx = queue.isNotEmpty ? queueIndex.clamp(0, effectiveQueue.length - 1) : 0;
    } else if (isFromSearch || queue.isEmpty) {
      // User tapped from search results or tapped a single track!
      // NEVER use search keyword results. Build pure mood queue matching this song!
      effectiveQueue = _buildSmartMoodQueue(
        effectiveSong,
        songMood,
        existingQueue: const [],
        language: songLang,
      );
      effectiveIdx = 0;
      _loadMoodSuggestionsAsync(effectiveSong, songMood, songLang);
    } else {
      // Check if the provided queue is ALREADY a pure dedicated queue for this mood
      final sameMoodCount = queue.where((s) => RelevanceEngine.detectSongMood(s) == songMood).length;
      final isAlreadyDedicatedQueue = queue.length > 3 && (sameMoodCount / queue.length) >= 0.75;

      if (isAlreadyDedicatedQueue) {
        effectiveQueue = queue;
        effectiveIdx = queueIndex.clamp(0, effectiveQueue.length - 1);
      } else {
        // Automatically build a smart queue containing ONLY songs matching this song's mood!
        effectiveQueue = _buildSmartMoodQueue(
          effectiveSong,
          songMood,
          existingQueue: queue,
          language: songLang,
        );
        effectiveIdx = 0;
      }
    }

    state = state.copyWith(
      currentSong: effectiveSong,
      queue: effectiveQueue,
      queueIndex: effectiveIdx,
      position: Duration.zero,
      duration: effectiveSong.durationMs > 0
          ? Duration(milliseconds: effectiveSong.durationMs)
          : Duration.zero,
      isLoading: true,
      showFullPlayer: openFullPlayer ? true : state.showFullPlayer,
      clearError: true,
    );

    try {
      final source = AudioSource.uri(
        Uri.parse(audioUrl),
        tag: MediaItem(
          id: effectiveSong.videoId,
          title: effectiveSong.title,
          artist: effectiveSong.channelTitle,
          artUri: effectiveSong.thumbnailUrl.isNotEmpty
              ? Uri.parse(RelevanceEngine.getSafeThumbnailUrl(
                  effectiveSong.thumbnailUrl,
                  videoId: effectiveSong.videoId,
                ))
              : null,
          duration: Duration(milliseconds: effectiveSong.durationMs),
        ),
      );

      // Do NOT call _player.stop() here. Calling stop() deactivates the audio
      // pipeline and causes browsers on Web to block subsequent autoplay calls
      // with NotAllowedError! setAudioSource seamlessly loads the new source.
      await _player.setAudioSource(
        source,
        initialPosition: startPositionSec > 0
            ? Duration(milliseconds: (startPositionSec * 1000).round())
            : Duration.zero,
      );

      if (autoPlay) await _player.play();

      // Immediately calibrate guest start position after buffering delay
      if (isGuestSync && autoPlay && ListenTogetherService.instance.isInRoom && !ListenTogetherService.instance.isHost) {
        final expectedHostPos = ListenTogetherService.instance.getExpectedHostPosition();
        if (expectedHostPos > 0) {
          final curPos = _player.position.inMilliseconds / 1000.0;
          final diff = (expectedHostPos - curPos).abs();
          if (diff > 0.15) {
            debugPrint('[PlayerNotifier] Calibrating guest after buffer delay: cur=${curPos}s -> host=${expectedHostPos}s (diff=${diff}s)');
            await _player.seek(Duration(milliseconds: (expectedHostPos * 1000).round()));
          }
        }
      }

      // Sync with Listen Together room if Host
      if (ListenTogetherService.instance.isInRoom && ListenTogetherService.instance.isHost) {
        final actualHostPos = _player.position.inMilliseconds / 1000.0;
        ListenTogetherService.instance.hostChangeSong(
          effectiveSong,
          actualHostPos > 0 ? actualHostPos : startPositionSec,
        );
      }

      // Sync with ISAI Connect
      IsaiConnectService.instance.syncLocalPlayback(
        song: effectiveSong,
        isPlaying: autoPlay,
        position: startPositionSec > 0
            ? Duration(milliseconds: (startPositionSec * 1000).round())
            : Duration.zero,
        duration: Duration(milliseconds: effectiveSong.durationMs),
        volume: state.volume,
        queueIndex: effectiveIdx,
      );

      onSongStarted?.call(effectiveSong);

      // Track recently played locally and in Firebase cloud
      await LocalStorageService.instance.addRecentlyPlayed(effectiveSong);
      CloudLibraryService.instance.recordListeningHistory(effectiveSong);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Playback failed: $e');
      if (_isAutoAdvancing) {
        Future.delayed(const Duration(milliseconds: 400), () {
          playNext();
        });
      }
    }
  }

  Future<void> playQueue(List<Song> queue, {int startIndex = 0, bool isUserPlaylist = false}) async {
    if (queue.isEmpty) return;
    final song = queue[startIndex.clamp(0, queue.length - 1)];
    await playSong(song, queue: queue, queueIndex: startIndex, isUserPlaylist: isUserPlaylist);
  }

  void pause() {
    _player.pause();
    final curPos = _player.position.inMilliseconds / 1000.0;
    if (ListenTogetherService.instance.isInRoom && ListenTogetherService.instance.isHost) {
      ListenTogetherService.instance.hostPause(curPos);
    }
    IsaiConnectService.instance.syncLocalPlayback(
      song: state.currentSong,
      isPlaying: false,
      position: _player.position,
      duration: state.duration,
      volume: state.volume,
      queueIndex: state.queueIndex,
    );
  }

  void resume() {
    _player.play();
    final curPos = _player.position.inMilliseconds / 1000.0;
    if (ListenTogetherService.instance.isInRoom && ListenTogetherService.instance.isHost) {
      ListenTogetherService.instance.hostPlay(curPos);
    }
    IsaiConnectService.instance.syncLocalPlayback(
      song: state.currentSong,
      isPlaying: true,
      position: _player.position,
      duration: state.duration,
      volume: state.volume,
      queueIndex: state.queueIndex,
    );
  }

  void togglePlayPause() {
    if (state.isPlaying) {
      pause();
    } else {
      resume();
    }
  }

  Future<void> seekTo(Duration position) async {
    await _player.seek(position);
    if (ListenTogetherService.instance.isInRoom && ListenTogetherService.instance.isHost) {
      ListenTogetherService.instance.hostSeek(position.inMilliseconds / 1000.0);
    }
    IsaiConnectService.instance.syncLocalPlayback(
      song: state.currentSong,
      isPlaying: state.isPlaying,
      position: position,
      duration: state.duration,
      volume: state.volume,
      queueIndex: state.queueIndex,
    );
  }

  Future<void> seekToFraction(double fraction) async {
    final ms = (state.duration.inMilliseconds * fraction).round();
    await seekTo(Duration(milliseconds: ms));
  }

  Future<void> playNext() async {
    // In Party Room, guests cannot advance or skip songs
    if (ListenTogetherService.instance.isInRoom && !ListenTogetherService.instance.isHost) {
      final hostName = ListenTogetherService.instance.currentRoom.value?.hostDeviceName ?? 'Host';
      state = state.copyWith(error: '👑 Only Host ($hostName) can skip songs');
      return;
    }

    final queue = state.queue;
    final idx = state.queueIndex;
    if (queue.isEmpty) return;

    if (state.loopMode == LoopMode.one) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }

    int nextIdx;
    if (state.isShuffle && queue.length > 1) {
      final availableIndices = List.generate(queue.length, (i) => i)..remove(idx);
      nextIdx = (availableIndices..shuffle()).first;
    } else {
      nextIdx = idx + 1;
    }

    if (nextIdx < queue.length) {
      await playSong(
        queue[nextIdx],
        queue: queue,
        queueIndex: nextIdx,
        openFullPlayer: false,
        isUserPlaylist: true,
      );
    } else if (state.loopMode == LoopMode.all) {
      await playSong(
        queue[0],
        queue: queue,
        queueIndex: 0,
        openFullPlayer: false,
        isUserPlaylist: true,
      );
    } else {
      // Replenish queue with more songs of the current mood (Infinite auto-play)
      final current = state.currentSong;
      if (current != null) {
        final currentMood = RelevanceEngine.detectSongMood(current);
        final detectedLang = RelevanceEngine.detectSongLanguage(current);
        final songLang = detectedLang.isNotEmpty ? detectedLang : 'tamil';

        final catalogPool = CatalogResolver.getSongsByMood(currentMood);
        final freshCandidates = catalogPool.where((s) =>
            s.videoId != current.videoId &&
            queue.none((q) => q.videoId == s.videoId || RelevanceEngine.isSameSongOrDuplicate(q, s))
        ).toList();

        final relevantAdditional = RelevanceEngine.buildRelevantQueue(
          current,
          freshCandidates,
          preferredLanguages: [songLang],
          maxItems: 30,
          sessionSeed: current,
        ).where((s) => s.videoId != current.videoId).toList();

        if (relevantAdditional.isNotEmpty) {
          final updatedQueue = [...queue, ...relevantAdditional];
          await playSong(
            relevantAdditional.first,
            queue: updatedQueue,
            queueIndex: queue.length,
            openFullPlayer: false,
            isUserPlaylist: true,
          );
          return;
        }
      }

      // If no fresh candidate found, loop back to start of queue
      if (queue.isNotEmpty) {
        await playSong(
          queue[0],
          queue: queue,
          queueIndex: 0,
          openFullPlayer: false,
          isUserPlaylist: true,
        );
      } else {
        onQueueExhausted?.call();
      }
    }
  }

  Future<void> playPrevious() async {
    // In Party Room, guests cannot skip songs
    if (ListenTogetherService.instance.isInRoom && !ListenTogetherService.instance.isHost) {
      return;
    }

    final queue = state.queue;
    final idx = state.queueIndex;
    if (queue.isEmpty) return;

    // If >3 sec played, restart current song
    if (state.position.inSeconds > 3) {
      await seekTo(Duration.zero);
      return;
    }

    int prevIdx;
    if (state.isShuffle && queue.length > 1) {
      final availableIndices = List.generate(queue.length, (i) => i)..remove(idx);
      prevIdx = (availableIndices..shuffle()).first;
    } else {
      prevIdx = idx - 1;
    }

    if (prevIdx >= 0 && prevIdx < queue.length) {
      await playSong(
        queue[prevIdx],
        queue: queue,
        queueIndex: prevIdx,
        openFullPlayer: false,
        isUserPlaylist: true,
      );
    } else {
      await seekTo(Duration.zero);
    }
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    await _player.setVolume(clamped);
    if (ListenTogetherService.instance.isInRoom && ListenTogetherService.instance.isHost) {
      ListenTogetherService.instance.hostSetVolume((clamped * 100).round());
    }
    IsaiConnectService.instance.syncLocalPlayback(
      song: state.currentSong,
      isPlaying: state.isPlaying,
      position: state.position,
      duration: state.duration,
      volume: clamped,
      queueIndex: state.queueIndex,
    );
  }

  void toggleShuffle() {
    final newShuffle = !state.isShuffle;
    state = state.copyWith(isShuffle: newShuffle);
    _player.setShuffleModeEnabled(newShuffle);
  }

  void cycleLoopMode() {
    final next = state.loopMode == LoopMode.off
        ? LoopMode.all
        : state.loopMode == LoopMode.all
            ? LoopMode.one
            : LoopMode.off;
    state = state.copyWith(loopMode: next);
    _player.setLoopMode(next);
  }

  void openFullPlayer() => state = state.copyWith(showFullPlayer: true);
  void closeFullPlayer() => state = state.copyWith(showFullPlayer: false);

  Future<void> setSpeed(double speed) async {
    final validSpeed = speed.clamp(0.5, 2.0);
    await _player.setSpeed(validSpeed);
    state = state.copyWith(speed: validSpeed);
  }

  void setAudioQuality(String quality) {
    state = state.copyWith(audioQuality: quality);
  }

  void setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes == null || minutes <= 0) {
      state = state.copyWith(clearSleepTimer: true);
      return;
    }

    state = state.copyWith(sleepTimerMinutes: minutes);
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      pause();
      state = state.copyWith(clearSleepTimer: true);
    });
  }

  // Add/remove from queue
  void addToQueue(Song song) {
    if (state.queue.any((s) => s.videoId == song.videoId)) return;
    state = state.copyWith(queue: [...state.queue, song]);
  }

  void addNextInQueue(Song song) {
    final queue = [...state.queue];
    final insertIdx = state.queueIndex + 1;
    queue.insert(insertIdx.clamp(0, queue.length), song);
    state = state.copyWith(queue: queue);
  }

  void removeAtQueueIndex(int index) {
    if (index < 0 || index >= state.queue.length) return;
    final newQueue = List<Song>.from(state.queue)..removeAt(index);
    int newIndex = state.queueIndex;

    if (index < state.queueIndex) {
      newIndex = (newIndex - 1).clamp(0, newQueue.isEmpty ? 0 : newQueue.length - 1);
      state = state.copyWith(queue: newQueue, queueIndex: newIndex);
    } else if (index == state.queueIndex) {
      if (newQueue.isEmpty) {
        pause();
        state = state.copyWith(queue: [], queueIndex: 0, clearSong: true);
      } else {
        newIndex = newIndex.clamp(0, newQueue.length - 1);
        playSong(newQueue[newIndex], queue: newQueue, queueIndex: newIndex, openFullPlayer: false);
      }
    } else {
      state = state.copyWith(queue: newQueue);
    }
  }

  void removeFromQueue(String videoId) {
    final idx = state.queue.indexWhere((s) => s.videoId == videoId);
    if (idx != -1) {
      removeAtQueueIndex(idx);
    }
  }

  void reorderQueue(int oldIndex, int newIndex) {
    _moveQueueSong(oldIndex, newIndex);
  }

  void reorderUpNext(int oldOffset, int newOffset) {
    final base = state.queueIndex + 1;
    _moveQueueSong(base + oldOffset, base + newOffset);
  }

  void _moveQueueSong(int from, int to) {
    if (from < 0 || from >= state.queue.length) return;
    if (to < 0 || to >= state.queue.length) return;
    if (from == to) return;

    final newQueue = List<Song>.from(state.queue);
    final movedSong = newQueue.removeAt(from);
    newQueue.insert(to, movedSong);

    // Keep currentSong playing index strictly synced
    int newQueueIndex = state.queueIndex;
    if (state.currentSong != null) {
      final currentIdx = newQueue.indexWhere((s) => s.videoId == state.currentSong!.videoId);
      if (currentIdx != -1) {
        newQueueIndex = currentIdx;
      }
    } else {
      if (from == state.queueIndex) {
        newQueueIndex = to;
      } else if (from < state.queueIndex && to >= state.queueIndex) {
        newQueueIndex -= 1;
      } else if (from > state.queueIndex && to <= state.queueIndex) {
        newQueueIndex += 1;
      }
    }

    state = state.copyWith(queue: newQueue, queueIndex: newQueueIndex);
  }

  void clearQueueExceptCurrent() {
    final current = state.currentSong;
    if (current != null) {
      state = state.copyWith(queue: [current], queueIndex: 0);
    } else {
      state = state.copyWith(queue: [], queueIndex: 0);
    }
  }

  void _handlePlaybackComplete() {
    final currentSong = state.currentSong;
    if (currentSong == null) return;

    // Prevent duplicate triggers for the same song completion within 2.5 seconds
    final now = DateTime.now();
    if (_lastCompletedSongId == currentSong.videoId &&
        _lastCompletedTime != null &&
        now.difference(_lastCompletedTime!).inMilliseconds < 2500) {
      return;
    }

    if (_isAutoAdvancing) return;

    // In Party Room, guests must follow the Host and never auto-advance independently
    if (ListenTogetherService.instance.isInRoom && !ListenTogetherService.instance.isHost) {
      debugPrint('[PlayerNotifier] Guest in Party Room reached song end. Awaiting host advancement.');
      return;
    }

    _lastCompletedSongId = currentSong.videoId;
    _lastCompletedTime = now;
    _isAutoAdvancing = true;

    // Transition immediately without artificial delay to preserve browser audio session continuity
    Future.microtask(() async {
      try {
        await playNext();
      } catch (e) {
        debugPrint('[PlayerNotifier] Error advancing to next song: $e');
      } finally {
        _isAutoAdvancing = false;
      }
    });
  }

  // Save session on song changes
  Future<void> saveCurrentSession() async {
    final song = state.currentSong;
    if (song == null) return;
    await LocalStorageService.instance.savePlaybackSession(
      song: song,
      queue: state.queue,
      queueIndex: state.queueIndex,
      positionSec: state.position.inSeconds.toDouble(),
      wasPlaying: state.isPlaying,
    );
  }

  Future<void> playWithQueue(Song song, List<Song> queue, {bool isUserPlaylist = true}) async {
    final idx = queue.indexWhere((s) => s.videoId == song.videoId);
    await playSong(song, queue: queue, queueIndex: idx >= 0 ? idx : 0, isUserPlaylist: isUserPlaylist);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}

// ── Providers ─────────────────────────────────────────────────────────────────

final audioPlayerProvider = Provider<AudioPlayer>((ref) {
  final player = AudioPlayer();
  ref.onDispose(player.dispose);
  return player;
});

final playerProvider = StateNotifierProvider<PlayerNotifier, PlayerState>((ref) {
  final player = ref.watch(audioPlayerProvider);
  final api = ref.watch(musicApiServiceProvider);
  return PlayerNotifier(player, api);
});

// Alias for MainViewModel ytPlayerController equivalence
final playerControllerProvider = playerProvider;

// Convenience providers
final currentSongProvider = Provider<Song?>((ref) {
  return ref.watch(playerProvider).currentSong;
});

final isPlayingProvider = Provider<bool>((ref) {
  return ref.watch(playerProvider).isPlaying;
});

final playerQueueProvider = Provider<List<Song>>((ref) {
  return ref.watch(playerProvider).queue;
});

