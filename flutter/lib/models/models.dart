// ISAI Song Model - Dart equivalent of YouTubeSong.kt
class Song {
  final String videoId;
  final String title;
  final String channelTitle;
  final String thumbnailUrl;
  final String? audioUrl;
  final String language;
  final int durationMs;
  final String durationFormatted;
  final String? viewCountFormatted;
  final int playCount;
  final String? year;

  const Song({
    required this.videoId,
    required this.title,
    required this.channelTitle,
    required this.thumbnailUrl,
    this.audioUrl,
    this.language = '',
    this.durationMs = 0,
    this.durationFormatted = '',
    this.viewCountFormatted,
    this.playCount = 0,
    this.year,
  });

  Song copyWith({
    String? videoId,
    String? title,
    String? channelTitle,
    String? thumbnailUrl,
    String? audioUrl,
    String? language,
    int? durationMs,
    String? durationFormatted,
    String? viewCountFormatted,
    int? playCount,
    String? year,
  }) =>
      Song(
        videoId: videoId ?? this.videoId,
        title: title ?? this.title,
        channelTitle: channelTitle ?? this.channelTitle,
        thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
        audioUrl: audioUrl ?? this.audioUrl,
        language: language ?? this.language,
        durationMs: durationMs ?? this.durationMs,
        durationFormatted: durationFormatted ?? this.durationFormatted,
        viewCountFormatted: viewCountFormatted ?? this.viewCountFormatted,
        playCount: playCount ?? this.playCount,
        year: year ?? this.year,
      );

  factory Song.fromJson(Map<String, dynamic> json) => Song(
        videoId: json['videoId'] as String? ?? '',
        title: json['title'] as String? ?? '',
        channelTitle: json['channelTitle'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        audioUrl: json['audioUrl'] as String?,
        language: json['language'] as String? ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        durationFormatted: json['durationFormatted'] as String? ?? '',
        viewCountFormatted: json['viewCountFormatted'] as String?,
        playCount: (json['playCount'] as num?)?.toInt() ?? 0,
        year: json['year'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'videoId': videoId,
        'title': title,
        'channelTitle': channelTitle,
        'thumbnailUrl': thumbnailUrl,
        'audioUrl': audioUrl,
        'language': language,
        'durationMs': durationMs,
        'durationFormatted': durationFormatted,
        'viewCountFormatted': viewCountFormatted,
        'playCount': playCount,
        'year': year,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Song && videoId == other.videoId;

  @override
  int get hashCode => videoId.hashCode;
}

// UserProfile model
class UserProfile {
  final String id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final bool isLoggedIn;
  final List<String> preferredLanguages;
  final bool isPremium;
  final String selectedPlan;
  final String subscriptionStatus;
  final bool isTester;
  final String updateChannel;

  const UserProfile({
    required this.id,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.isLoggedIn = false,
    this.preferredLanguages = const ['tamil'],
    this.isPremium = false,
    this.selectedPlan = 'FREE',
    this.subscriptionStatus = 'FREE',
    this.isTester = false,
    this.updateChannel = 'STABLE',
  });

  UserProfile copyWith({
    String? id,
    String? displayName,
    String? email,
    String? photoUrl,
    bool? isLoggedIn,
    List<String>? preferredLanguages,
    bool? isPremium,
    String? selectedPlan,
    String? subscriptionStatus,
    bool? isTester,
    String? updateChannel,
  }) =>
      UserProfile(
        id: id ?? this.id,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        photoUrl: photoUrl ?? this.photoUrl,
        isLoggedIn: isLoggedIn ?? this.isLoggedIn,
        preferredLanguages: preferredLanguages ?? this.preferredLanguages,
        isPremium: isPremium ?? this.isPremium,
        selectedPlan: selectedPlan ?? this.selectedPlan,
        subscriptionStatus: subscriptionStatus ?? this.subscriptionStatus,
        isTester: isTester ?? this.isTester,
        updateChannel: updateChannel ?? this.updateChannel,
      );

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String? ?? '',
        displayName: json['displayName'] as String? ?? 'ISAI Listener',
        email: json['email'] as String? ?? '',
        photoUrl: json['photoUrl'] as String?,
        isLoggedIn: json['isLoggedIn'] as bool? ?? false,
        preferredLanguages: List<String>.from(json['preferredLanguages'] as List? ?? ['tamil']),
        isPremium: json['isPremium'] as bool? ?? false,
        selectedPlan: json['selectedPlan'] as String? ?? 'FREE',
        subscriptionStatus: json['subscriptionStatus'] as String? ?? 'FREE',
        isTester: json['isTester'] as bool? ?? false,
        updateChannel: json['updateChannel'] as String? ?? 'STABLE',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
        'isLoggedIn': isLoggedIn,
        'preferredLanguages': preferredLanguages,
        'isPremium': isPremium,
        'selectedPlan': selectedPlan,
        'subscriptionStatus': subscriptionStatus,
        'isTester': isTester,
        'updateChannel': updateChannel,
      };
}

// UserPlaylist model
class UserPlaylist {
  final String id;
  final String name;
  final List<Song> songs;
  final bool isPublic;
  final String creatorId;
  final String creatorName;
  final int createdAt;
  final String? coverUrl;

  const UserPlaylist({
    required this.id,
    required this.name,
    this.songs = const [],
    this.isPublic = false,
    this.creatorId = '',
    this.creatorName = '',
    this.createdAt = 0,
    this.coverUrl,
  });

  factory UserPlaylist.fromJson(Map<String, dynamic> json) => UserPlaylist(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        songs: (json['songs'] as List? ?? [])
            .map((e) => Song.fromJson(e as Map<String, dynamic>))
            .toList(),
        isPublic: json['isPublic'] as bool? ?? false,
        creatorId: json['creatorId'] as String? ?? '',
        creatorName: json['creatorName'] as String? ?? '',
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        coverUrl: json['coverUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'songs': songs.map((s) => s.toJson()).toList(),
        'isPublic': isPublic,
        'creatorId': creatorId,
        'creatorName': creatorName,
        'createdAt': createdAt,
        'coverUrl': coverUrl,
      };
}

// SearchPlaylistItem model matching Kotlin SearchPlaylistItem
class SearchPlaylistItem {
  final String id;
  final String title;
  final String subtitle;
  final String coverUrl;
  final String language;
  final String searchQuery;
  final bool isCategory;

  const SearchPlaylistItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    this.language = 'Tamil',
    this.searchQuery = '',
    this.isCategory = true,
  });
}

