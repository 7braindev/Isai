import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'firebase_options.dart';
import 'services/local_storage_service.dart';
import 'services/listen_together_service.dart';
import 'services/isai_connect_service.dart';
import 'services/cloud_library_service.dart';
import 'providers/connect_providers.dart';
import 'theme/app_theme.dart';
import 'router/app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Status bar styling
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  // Portrait mode only (mobile)
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  // Local storage init
  await LocalStorageService.instance.init();
  await Hive.initFlutter();

  // Background audio service init (mobile only)
  if (!kIsWeb) {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.saavn.music.channel.audio',
        androidNotificationChannelName: 'ISAI Playback',
        androidNotificationOngoing: true,
        androidNotificationIcon: 'mipmap/ic_launcher',
      );
    } catch (e) {
      debugPrint('JustAudioBackground init skipped/failed: $e');
    }
  }

  // Firebase init
  try {
    if (kIsWeb) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
    } else {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  // Connect, Room & Cloud Library Services init
  try {
    await ListenTogetherService.instance.init();
    await IsaiConnectService.instance.init();
    await CloudLibraryService.instance.init();
  } catch (e) {
    debugPrint('Connect services init error: $e');
  }

  runApp(
    const ProviderScope(
      child: IsaiApp(),
    ),
  );
}

class IsaiApp extends ConsumerWidget {
  const IsaiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(connectBridgeProvider);
    final router = ref.watch(appRouterProvider);

    final themeMode = ref.watch(appThemeModeProvider);
    final isDark = themeMode == AppThemeMode.dark;

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: isDark ? AppTheme.deepNight : const Color(0xFFF8FAFC),
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );

    return MaterialApp.router(
      title: 'ISAI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.getTheme(themeMode),
      routerConfig: router,
    );
  }
}
