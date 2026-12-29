// lib/main.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'models/game_models.dart';
import 'screens/loading_splash_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/game_screen.dart';
import 'services/ad_service.dart';
import 'services/journey_progress.dart';
import 'services/sound_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdService.instance.initialize();
  await SoundService.instance.initialize();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  final prefs = await SharedPreferences.getInstance();
  final chosen = PaperTheme.values.firstWhere(
      (t) => t.name == prefs.getString('paperTheme'),
      orElse: () => PaperTheme.zen);
  runApp(EightNeighborsApp(initialTheme: chosen));
}

class EightNeighborsApp extends StatelessWidget {
  final PaperTheme initialTheme;
  const EightNeighborsApp({super.key, this.initialTheme = PaperTheme.zen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Eight Neighbors',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF000033),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF6B46C1),
          secondary: Color(0xFF3B82F6),
        ),
      ),
      home: _AppNavigator(initialTheme),
    );
  }
}

class _AppNavigator extends StatefulWidget {
  final PaperTheme theme;
  const _AppNavigator(this.theme);

  @override
  State<_AppNavigator> createState() => _AppNavigatorState();
}

class _AppNavigatorState extends State<_AppNavigator> {
  final _progress = JourneyProgress();
  late final Future<void> _loaded;
  @override
  void initState() {
    super.initState();
    _loaded = _progress.load();
  }

  bool _loading = true;
  AppScreen _screen = AppScreen.splash;
  late GameSettings _settings = GameSettings(theme: widget.theme);

  void _goToGame() => setState(() => _screen = AppScreen.playing);
  void _goToSplash() => setState(() => _screen = AppScreen.splash);
  void _goToSettings() => setState(() => _screen = AppScreen.settings);

  void _saveSettings(GameSettings s) {
    if (s.theme != _settings.theme) {
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString('paperTheme', s.theme.name));
    }
    SoundService.instance.enabled = s.soundEnabled;
    setState(() => _settings = s);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return LoadingSplashScreen(
        key: const ValueKey('loading'),
        onDone: () async {
          await _loaded;
          if (mounted) setState(() => _loading = false);
        },
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: switch (_screen) {
        AppScreen.splash => SplashScreen(
            key: const ValueKey('splash'),
            theme: _settings.theme,
            progress: _progress,
            onStartGame: _goToGame,
            onSettings: _goToSettings,
          ),
        AppScreen.settings => SettingsScreen(
            key: const ValueKey('settings'),
            settings: _settings,
            onSave: _saveSettings,
            onBack: _goToSplash,
          ),
        AppScreen.playing => GameScreen(
            key: const ValueKey('game'),
            settings: _settings,
            onExitToMenu: _goToSplash,
            onUpdateSettings: _saveSettings,
          ),
      },
    );
  }
}
