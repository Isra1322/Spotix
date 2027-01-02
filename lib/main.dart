import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/main_shell_page.dart';
import 'features/player/data/datasources/spotix_audio_handler.dart';
import 'features/player/presentation/providers/player_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SpotixAudioHandler audioHandler;
  try {
    audioHandler = await AudioService.init<SpotixAudioHandler>(
      builder: () => SpotixAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.example.spotix.channel.audio.v2',
        androidNotificationChannelName: 'Blue Up Reproductor',
        androidNotificationIcon: 'drawable/ic_stat_spotix',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
        androidShowNotificationBadge: true,
      ),
    );
  } catch (e) {
    debugPrint('Spotix AudioService.init error: $e');
    audioHandler = SpotixAudioHandler();
  }

  runApp(
    ProviderScope(
      overrides: [audioHandlerProvider.overrideWithValue(audioHandler)],
      child: const SpotixApp(),
    ),
  );
}

class SpotixApp extends ConsumerWidget {
  const SpotixApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(themeProvider);
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildDarkTheme(
        primary: palette.primary,
        secondary: palette.secondary,
      ),
      home: const MainShellPage(),
    );
  }
}
