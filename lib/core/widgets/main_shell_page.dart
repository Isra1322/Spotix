import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/equalizer/presentation/providers/equalizer_provider.dart';
import '../../features/library/presentation/pages/library_page.dart';
import '../../features/player/presentation/widgets/mini_player.dart';
import '../../features/songs/presentation/pages/home_page.dart';
import '../../features/songs/presentation/pages/permission_denied_page.dart';
import '../../features/songs/presentation/pages/search_page.dart';
import '../../features/songs/presentation/providers/songs_provider.dart';
import '../theme/app_theme.dart';
import '../utils/update_checker.dart';

class MainShellPage extends ConsumerStatefulWidget {
  const MainShellPage({super.key});

  @override
  ConsumerState<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends ConsumerState<MainShellPage> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      UpdateChecker.checkForUpdate(context);
    });
  }

  final _navigatorKeys = [
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
    GlobalKey<NavigatorState>(),
  ];

  @override
  Widget build(BuildContext context) {
    ref.watch(equalizerControllerProvider);
    final songsAsync = ref.watch(songsControllerProvider);

    return songsAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                'Cargando tu música...',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: AppColors.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Ocurrió un error al cargar las canciones:\n$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    ref.read(songsControllerProvider.notifier).retryPermission();
                  },
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (songsState) {
        if (!songsState.hasPermission) {
          return PermissionDeniedPage(
            status: songsState.permissionStatus,
            onRetry: () {
              ref.read(songsControllerProvider.notifier).retryPermission();
            },
          );
        }

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final currentNavigator = _navigatorKeys[_currentIndex].currentState;
            if (currentNavigator != null && currentNavigator.canPop()) {
              currentNavigator.pop();
            }
          },
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: IndexedStack(
              index: _currentIndex,
              children: [
                _TabNavigator(
                  navigatorKey: _navigatorKeys[0],
                  rootPage: const HomePage(),
                ),
                _TabNavigator(
                  navigatorKey: _navigatorKeys[1],
                  rootPage: const SearchPage(),
                ),
                _TabNavigator(
                  navigatorKey: _navigatorKeys[2],
                  rootPage: const LibraryPage(),
                ),
              ],
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MiniPlayer(),
                BottomNavigationBar(
                  currentIndex: _currentIndex,
                  onTap: (index) {
                    if (index == _currentIndex) {
                      _navigatorKeys[index]
                          .currentState
                          ?.popUntil((route) => route.isFirst);
                    } else {
                      setState(() => _currentIndex = index);
                    }
                  },
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.home_outlined),
                      activeIcon: Icon(Icons.home_rounded),
                      label: 'Inicio',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.search_rounded),
                      activeIcon: Icon(Icons.search_rounded),
                      label: 'Buscar',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.library_music_outlined),
                      activeIcon: Icon(Icons.library_music_rounded),
                      label: 'Tu Biblioteca',
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TabNavigator extends StatelessWidget {
  const _TabNavigator({
    required this.navigatorKey,
    required this.rootPage,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget rootPage;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => rootPage,
      ),
    );
  }
}
