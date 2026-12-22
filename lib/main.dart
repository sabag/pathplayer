import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/auth_controller.dart';
import 'providers/player_provider.dart';
import 'screens/browse_screen.dart';
import 'screens/login_screen.dart';
import 'screens/now_playing_screen.dart';

/// Root navigator key so playback can bring the Now Playing page to the front.
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: PathPlayerApp()));
}

class PathPlayerApp extends ConsumerWidget {
  const PathPlayerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    // Bring the Now Playing page to the front whenever the user starts a new
    // track or shuffles a directory.
    ref.listen<int>(nowPlayingRequestsProvider, (_, _) => _openNowPlaying(ref));

    return MaterialApp(
      title: 'PathPlayer',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ),
      home: _homeForState(authState),
    );
  }

  void _openNowPlaying(WidgetRef ref) {
    // Skip if the page is already on screen (e.g. a double tap).
    if (ref.read(nowPlayingVisibleProvider)) return;
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const NowPlayingScreen()),
    );
  }

  Widget _homeForState(AuthState state) {
    if (state is AuthLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (state is AuthUnauthenticated) {
      return LoginScreen(
        prefillUrl: state.prefillUrl,
        prefillUsername: state.prefillUsername,
        error: state.error,
      );
    }

    return const BrowseScreen();
  }
}
