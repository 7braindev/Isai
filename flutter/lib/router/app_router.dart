import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/search/search_screen.dart';
import '../screens/library/library_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/auth/login_screen.dart';
import '../widgets/main_scaffold.dart';

import '../screens/playlist/playlist_detail_screen.dart';
import '../models/models.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => const NoTransitionPage(child: SplashScreen()),
      ),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) => const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/search',
            pageBuilder: (context, state) => const NoTransitionPage(child: SearchScreen()),
          ),
          GoRoute(
            path: '/library',
            pageBuilder: (context, state) => const NoTransitionPage(child: LibraryScreen()),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => const NoTransitionPage(child: ProfileScreen()),
          ),
          GoRoute(
            path: '/settings',
            redirect: (context, state) => '/profile',
          ),
        ],
      ),
      GoRoute(
        path: '/playlist',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return PlaylistDetailScreen(
            playlistId: extra['id'] as String? ?? '',
            title: extra['title'] as String? ?? 'Playlist',
            subtitle: extra['subtitle'] as String? ?? 'ISAI Curated',
            coverUrl: extra['coverUrl'] as String? ?? '',
            searchQuery: extra['searchQuery'] as String? ?? '',
            initialSongs: extra['songs'] as List<Song>?,
          );
        },
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
    ],
  );
});

