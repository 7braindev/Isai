// home_screen.dart
// ISAI - Tamil & Multilingual Music Streaming App
// Full 1:1 Kotlin parity: Trending Carousel, Continue Listening, Featured Curated Catalogs, Mood Cards, Artists & Quick Picks

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../catalogs/catalog_resolver.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/player_provider.dart';
import '../../theme/app_theme.dart';
import '../../util/relevance_engine.dart';
import '../../services/listen_together_service.dart';
import '../../providers/connect_providers.dart';
import '../../widgets/listen_together_bottom_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _selectedMood = 'All';

  final _moods = [
    'All',
    '💖 Love',
    '🎶 Melody',
    '⚡ Kuthu',
    '💥 Mass',
    '🥁 Gaana',
    '🪔 Devotional',
    '🌧️ Sad',
  ];

  static const _moodCards = [
    {
      'title': 'Love 💖',
      'query': 'Love',
      'colors': [Color(0xFFEC4899), Color(0xFF8B5CF6)],
      'imageUrl': 'https://images.unsplash.com/photo-1518199266791-5375a83190b7?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Chill ☕',
      'query': 'Melody',
      'colors': [Color(0xFF6366F1), Color(0xFFA855F7)],
      'imageUrl': 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Gym ⚡',
      'query': 'Mass',
      'colors': [Color(0xFF10B981), Color(0xFF06B6D4)],
      'imageUrl': 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Party 🎉',
      'query': 'Kuthu',
      'colors': [Color(0xFFF43F5E), Color(0xFFF97316)],
      'imageUrl': 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Gaana 🥁',
      'query': 'Gaana',
      'colors': [Color(0xFFFF5722), Color(0xFFFF9800)],
      'imageUrl': 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Sad 🌧️',
      'query': 'Sad',
      'colors': [Color(0xFF3B82F6), Color(0xFF6366F1)],
      'imageUrl': 'https://images.unsplash.com/photo-1518495973542-4542c06a5843?auto=format&fit=crop&w=600&q=80',
    },
    {
      'title': 'Bhakti 🪔',
      'query': 'Devotional',
      'colors': [Color(0xFFF97316), Color(0xFFEAB308)],
      'imageUrl': 'https://images.unsplash.com/photo-1545232979-8bf68ee9b1af?auto=format&fit=crop&w=600&q=80',
    },
  ];

  static const _popularArtists = [
    {
      'name': 'Anirudh Ravichander',
      'role': 'Rockstar • Composer',
      'image': 'https://c.saavncdn.com/artists/Anirudh_Ravichander_003_20260121134149_500x500.jpg',
      'query': 'Anirudh Ravichander Tamil hits',
    },
    {
      'name': 'A.R. Rahman',
      'role': 'Mozart of Madras',
      'image': 'https://c.saavncdn.com/artists/AR_Rahman_002_20210120084455_500x500.jpg',
      'query': 'A R Rahman Tamil hits',
    },
    {
      'name': 'Yuvan Shankar Raja',
      'role': 'BGM King • Composer',
      'image': 'https://c.saavncdn.com/artists/Yuvan_Shankar_Raja_002_20180802174245_500x500.jpg',
      'query': 'Yuvan Shankar Raja Tamil hits',
    },
    {
      'name': 'Harris Jayaraj',
      'role': 'Melody King',
      'image': 'https://c.saavncdn.com/artists/Harris_Jayaraj_002_20230718071330_500x500.jpg',
      'query': 'Harris Jayaraj Tamil hits',
    },
    {
      'name': 'Sid Sriram',
      'role': 'Soulful Vocalist',
      'image': 'https://c.saavncdn.com/artists/Sid_Sriram_005_20240425180600_500x500.jpg',
      'query': 'Sid Sriram Tamil hits',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(homeFeedProvider);
    final libraryState = ref.watch(libraryProvider);
    final userProfile = ref.watch(userProfileProvider);
    final currentSong = ref.watch(currentSongProvider);
    final featuredPlaylists = CatalogResolver.getFeaturedPlaylists();
    final currentRoom = ref.watch(currentRoomProvider);

    final userName = userProfile?.displayName.trim().isNotEmpty == true
        ? userProfile!.displayName
        : 'Listener';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? AppTheme.onSurfaceVariant : const Color(0xFF64748B);
    final cardBg = isDark ? AppTheme.surfaceVariant : Colors.white;
    final cardBorder = isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0);
    final chipBg = isDark ? AppTheme.surface : const Color(0xFFF1F5F9);
    final chipBorder = isDark ? AppTheme.divider : const Color(0xFFE2E8F0);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.primary,
          backgroundColor: isDark ? AppTheme.surface : Colors.white,
          onRefresh: () async {
            await ref.read(homeFeedProvider.notifier).fetchFeed();
          },
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── Header: Brand Logo, Welcome & Profile ──────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome, $userName 👋',
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Let\'s play some music 🎵',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      // Listen Together (Room) Button
                      GestureDetector(
                        onTap: () => ListenTogetherBottomSheet.show(context, currentSong: currentSong),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: currentRoom != null
                                ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                : chipBg,
                            border: Border.all(
                              color: currentRoom != null
                                  ? const Color(0xFF10B981)
                                  : chipBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                Icons.groups_rounded,
                                color: currentRoom != null
                                    ? const Color(0xFF10B981)
                                    : textSecondary,
                                size: 20,
                              ),
                              if (currentRoom != null)
                                Positioned(
                                  right: 6,
                                  top: 6,
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Active Listen Together Room Banner (if active) ──────
              if (currentRoom != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: GestureDetector(
                      onTap: () => ListenTogetherBottomSheet.show(context, currentSong: currentSong),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF10B981).withValues(alpha: 0.22),
                              (isDark ? AppTheme.surfaceVariant : Colors.white).withValues(alpha: 0.85),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.groups_rounded,
                                color: Color(0xFF10B981),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'PARTY ROOM: ${currentRoom.roomId}',
                                        style: const TextStyle(
                                          color: Color(0xFF10B981),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${currentRoom.devices.length}/3 ONLINE',
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    currentRoom.hostDeviceId == ListenTogetherService.instance.deviceId
                                        ? '👑 You are the Host • Audio syncing to all members'
                                        : '🎧 Synced with Host (${currentRoom.hostDeviceName})',
                                    style: TextStyle(
                                      color: textSecondary,
                                      fontSize: 11,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: Color(0xFF10B981),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // ── Mood & Genre Filter Pills ───────────────────────────
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 48,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    scrollDirection: Axis.horizontal,
                    itemCount: _moods.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final mood = _moods[i];
                      final isSelected = mood == _selectedMood;

                      return ChoiceChip(
                        label: Text(mood),
                        selected: isSelected,
                        selectedColor: AppTheme.primary,
                        backgroundColor: chipBg,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : textSecondary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 13,
                        ),
                        side: BorderSide(
                          color: isSelected ? AppTheme.primary : chipBorder,
                          width: 0.8,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        onSelected: (val) {
                          if (val && mood != 'All') {
                            final playlistMap = {
                              '💖 Love': {
                                'id': 'kadhal-vibes',
                                'title': 'Kadhal Vibes ❤️',
                                'subtitle': '50 Pure Romantic Classics',
                                'coverUrl': 'https://c.saavncdn.com/450/2-In-1-Hits-Of-Maddy-Tamil-2001-20190515150512-500x500.jpg',
                                'searchQuery': 'Kadhal Vibes',
                              },
                              '🎶 Melody': {
                                'id': 'iravu-melodies',
                                'title': 'Iravu Melodies 🌙',
                                'subtitle': '50 Quiet Nights & Gentle Melodies',
                                'coverUrl': 'https://c.saavncdn.com/203/Indira-Tamil-1993-20251014143719-500x500.jpg',
                                'searchQuery': 'Iravu Melodies',
                              },
                              '⚡ Kuthu': {
                                'id': 'semma-kuthu',
                                'title': 'Semma Kuthu ⚡',
                                'subtitle': '50 High-Voltage Kuthu Hits',
                                'coverUrl': 'https://c.saavncdn.com/510/Beast-Tamil-2022-20220504184736-500x500.jpg',
                                'searchQuery': 'Semma Kuthu',
                              },
                              '💥 Mass': {
                                'id': 'mass-mode',
                                'title': 'Mass Mode 💥',
                                'subtitle': '50 Pure Mass & Adrenaline Hits',
                                'coverUrl': 'https://c.saavncdn.com/187/Jailer-Tamil-2023-20230728081443-500x500.jpg',
                                'searchQuery': 'Mass Mode',
                              },
                              '🥁 Gaana': {
                                'id': 'gaana-pettai',
                                'title': 'Gaana Pettai 🥁',
                                'subtitle': '50 Chennai Gaana & Folk Beats',
                                'coverUrl': 'https://c.saavncdn.com/274/Anegan-Tamil-2014-20190822152158-500x500.jpg',
                                'searchQuery': 'Gaana Pettai',
                              },
                              '🪔 Devotional': {
                                'id': 'irai-isai',
                                'title': 'Irai Isai 🙏',
                                'subtitle': '50 Divine Tamil Prayers & Hymns',
                                'coverUrl': 'https://c.saavncdn.com/274/Bhakthi-Sangamam-Tamil-2003-20201009144033-500x500.jpg',
                                'searchQuery': 'Irai Isai',
                              },
                              '🌧️ Sad': {
                                'id': 'idhayam-pesuthey',
                                'title': 'Idhayam Pesuthey 💔',
                                'subtitle': '50 Soul-Stirring Heartfelt Melodies',
                                'coverUrl': 'https://c.saavncdn.com/134/Mudhal-Kanave-Tamil-2021-20211207181143-500x500.jpg',
                                'searchQuery': 'Idhayam Pesuthey',
                              },
                            };
                            final target = playlistMap[mood];
                            if (target != null) {
                              context.push('/playlist', extra: target);
                            }
                          }
                        },
                      );
                    },
                  ),
                ),
              ),

              // ── Continue Listening (Recently Played) ───────────────────────
              if (libraryState.recentlyPlayed.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: Text(
                      'Continue Listening 🎧',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 165,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: libraryState.recentlyPlayed.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 14),
                      itemBuilder: (context, i) {
                        final song = libraryState.recentlyPlayed[i];
                        final isThisPlaying =
                            currentSong?.videoId == song.videoId &&
                                ref.watch(isPlayingProvider);

                        return GestureDetector(
                          onTap: () {
                            ref
                                .read(playerControllerProvider.notifier)
                                .playSong(song, queue: libraryState.recentlyPlayed, queueIndex: i);
                          },
                          child: SizedBox(
                            width: 110,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        width: 110,
                                        height: 110,
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: isThisPlaying
                                                ? const Color(0xFFCCFF00)
                                                : cardBorder,
                                            width: isThisPlaying ? 2 : 1,
                                          ),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: CachedNetworkImage(
                                          imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                                            song.thumbnailUrl,
                                            videoId: song.videoId,
                                          ),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned.fill(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.3),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: Center(
                                          child: Icon(
                                            isThisPlaying
                                                ? Icons.equalizer_rounded
                                                : Icons.play_arrow_rounded,
                                            color: Colors.white,
                                            size: 28,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  song.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: isThisPlaying
                                        ? const Color(0xFFCCFF00)
                                        : textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

              // ── Trending Hero Carousel ────────────────────────────────────
              if (homeState.trendingSongs.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '🔥 Trending Chartbusters',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const Text(
                          'TOP HITS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 220,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: homeState.trendingSongs.take(10).length,
                      separatorBuilder: (context, index) => const SizedBox(width: 14),
                      itemBuilder: (context, i) {
                        final song = homeState.trendingSongs[i];
                        final isCurrent = currentSong?.videoId == song.videoId;

                        return GestureDetector(
                          onTap: () {
                            ref
                                .read(playerControllerProvider.notifier)
                                .playWithQueue(song, homeState.trendingSongs);
                          },
                          child: Container(
                            width: 160,
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isCurrent
                                    ? AppTheme.primary
                                    : cardBorder,
                                width: isCurrent ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(15)),
                                      child: CachedNetworkImage(
                                        imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                                          song.thumbnailUrl,
                                          videoId: song.videoId,
                                        ),
                                        width: 160,
                                        height: 140,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    // Rank Badge
                                    Positioned(
                                      top: 8,
                                      left: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.75),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: AppTheme.primary.withValues(alpha: 0.5),
                                          ),
                                        ),
                                        child: Text(
                                          '#${i + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: isCurrent
                                              ? AppTheme.primary
                                              : textPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        song.channelTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

              // ── What's Your Mood Today? 💫 (Mood & Category Cards) ────────
              if (_selectedMood == 'All') ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'What\'s Your Mood Today? 💫',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const Text(
                          'CATEGORIES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 110,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: _moodCards.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final card = _moodCards[i];
                        final colors = card['colors'] as List<Color>;

                        return GestureDetector(
                          onTap: () {
                            final targetMood = card['query'] as String;
                            final chipMatch = _moods.firstWhere(
                              (m) => m.toLowerCase().contains(targetMood.toLowerCase()),
                              orElse: () => targetMood,
                            );
                            setState(() => _selectedMood = chipMatch);
                            ref.read(homeFeedProvider.notifier).selectCategory(targetMood);
                          },
                          child: Container(
                            width: 145,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                colors: colors,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colors.first.withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: CachedNetworkImage(
                                      imageUrl: card['imageUrl'] as String,
                                      fit: BoxFit.cover,
                                      color: Colors.black.withValues(alpha: 0.4),
                                      colorBlendMode: BlendMode.darken,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  alignment: Alignment.bottomLeft,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.75),
                                      ],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    ),
                                  ),
                                  child: Text(
                                    card['title'] as String,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

              // ── Featured Curated Playlists (Editorial 50-Song Catalogs) ────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '📻 Featured Playlists',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const Text(
                        'EDITORIAL',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 210,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: featuredPlaylists.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 14),
                    itemBuilder: (context, i) {
                      final item = featuredPlaylists[i];

                      return GestureDetector(
                        onTap: () {
                          context.push(
                            '/playlist',
                            extra: {
                              'id': item.id,
                              'title': item.title,
                              'subtitle': item.subtitle,
                              'coverUrl': item.coverUrl,
                              'searchQuery': item.searchQuery,
                            },
                          );
                        },
                        child: SizedBox(
                          width: 140,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: CachedNetworkImage(
                                  imageUrl: item.coverUrl,
                                  width: 140,
                                  height: 140,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) => Container(
                                    width: 140,
                                    height: 140,
                                    color: cardBg,
                                    child: const Icon(Icons.queue_music_rounded,
                                        size: 40, color: AppTheme.primary),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                item.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // ── Mood & Activity Vibes ──────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
                  child: Text(
                    '🎶 Mood & Activity Vibes',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 2.2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final card = _moodCards[i];
                      final colors = card['colors'] as List<Color>;

                      return GestureDetector(
                        onTap: () {
                          context.push(
                            '/playlist',
                            extra: {
                              'id': 'mood_${card['title']}',
                              'title': card['title'] as String,
                              'subtitle': 'Mood Selection • ISAI',
                              'coverUrl': card['image'] as String,
                              'searchQuery': card['query'] as String,
                            },
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: colors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: colors.first.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              card['title'] as String,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: _moodCards.length,
                  ),
                ),
              ),

              // ── Popular Music Directors & Artists ─────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                  child: Text(
                    '🎤 Popular Artists',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 140,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: _popularArtists.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 16),
                    itemBuilder: (context, i) {
                      final artist = _popularArtists[i];

                      return GestureDetector(
                        onTap: () {
                          context.push(
                            '/playlist',
                            extra: {
                              'id': 'artist_${artist['name']}',
                              'title': artist['name'] as String,
                              'subtitle': artist['role'] as String,
                              'coverUrl': artist['image'] as String,
                              'searchQuery': artist['query'] as String,
                            },
                          );
                        },
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 40,
                              backgroundImage: CachedNetworkImageProvider(
                                artist['image'] as String,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: 90,
                              child: Text(
                                artist['name'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // ── Latest Releases ────────────────────────────────────────────
              if (homeState.latestReleases.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '🆕 Latest Releases',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const Text(
                          'Top 10 Fresh Hits',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final song = homeState.latestReleases[i];
                        final isCurrent = currentSong?.videoId == song.videoId;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppTheme.primary.withValues(alpha: isDark ? 0.08 : 0.12)
                                : (isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isCurrent
                                  ? AppTheme.primary.withValues(alpha: 0.3)
                                  : cardBorder,
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                            leading: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 20,
                                  child: Text(
                                    '${i + 1}'.padLeft(2, '0'),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: isCurrent
                                          ? AppTheme.primary
                                          : textSecondary.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: RelevanceEngine.getSafeThumbnailUrl(
                                      song.thumbnailUrl,
                                      videoId: song.videoId,
                                    ),
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ],
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: isCurrent ? AppTheme.primary : textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    song.year != null && song.year!.isNotEmpty ? song.year! : 'NEW',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              song.channelTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: textSecondary),
                            ),
                            trailing: Text(
                              song.durationFormatted,
                              style: TextStyle(fontSize: 12, color: textSecondary),
                            ),
                            onTap: () {
                              final top10 = homeState.latestReleases.take(10).toList();
                              ref.read(playerProvider.notifier).playWithQueue(
                                song,
                                top10,
                              );
                            },
                          ),
                        );
                      },
                      childCount: homeState.latestReleases.take(10).length,
                    ),
                  ),
                ),
              ],

              // ── Quick Picks ────────────────────────────────────────────────
              if (homeState.picksSongs.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Text(
                      '⚡ Quick Picks For You',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final song = homeState.picksSongs[i];
                        final isCurrent = currentSong?.videoId == song.videoId;
                        final isFav = libraryState.favorites.any((s) => s.videoId == song.videoId);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppTheme.primary.withValues(alpha: isDark ? 0.12 : 0.10)
                                : (isDark ? AppTheme.surface.withValues(alpha: 0.6) : Colors.white),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCurrent
                                  ? AppTheme.primary.withValues(alpha: 0.4)
                                  : cardBorder,
                            ),
                            boxShadow: isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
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
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isCurrent ? AppTheme.primary : textPrimary,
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
                                IconButton(
                                  iconSize: 20,
                                  icon: Icon(
                                    isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: isFav ? const Color(0xFFFF2D55) : textSecondary,
                                  ),
                                  onPressed: () {
                                    ref.read(libraryProvider.notifier).toggleFavorite(song);
                                  },
                                ),
                                IconButton(
                                  iconSize: 24,
                                  icon: Icon(
                                    isCurrent && ref.watch(isPlayingProvider)
                                        ? Icons.pause_circle_filled_rounded
                                        : Icons.play_circle_fill_rounded,
                                    color: isCurrent ? AppTheme.primary : textPrimary,
                                  ),
                                  onPressed: () {
                                    if (isCurrent) {
                                      ref.read(playerProvider.notifier).togglePlayPause();
                                    } else {
                                      ref.read(playerProvider.notifier).playWithQueue(
                                        song,
                                        homeState.picksSongs,
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                            onTap: () {
                              ref.read(playerProvider.notifier).playWithQueue(
                                song,
                                homeState.picksSongs,
                              );
                            },
                          ),
                        );
                      },
                      childCount: homeState.picksSongs.take(8).length,
                    ),
                  ),
                ),
              ],

              const SliverToBoxAdapter(
                child: SizedBox(height: 120),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
