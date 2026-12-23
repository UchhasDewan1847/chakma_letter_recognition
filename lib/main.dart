import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/letter_category.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/audio_service.dart';
import 'services/progress_store.dart';
import 'services/reminder_service.dart';

Future<void> main() async {
  // main is async now (we read a preference before the first frame), so
  // Flutter's plumbing must be initialised by hand — runApp normally does it.
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final seenOnboarding = prefs.getBool(seenOnboardingPrefsKey) ?? false;
  // One-time snapshot of pre-existing practice history, so the
  // progression-lock gate doesn't suddenly lock letters players already
  // reached before the gate existed. Must happen before any screen calls
  // ProgressStore.unlockedGlyphs.
  await ProgressStore.migrateLegacyUnlocks([
    for (final category in practiceCategories) ...category.letters,
  ]);
  // Re-schedules the daily reminder if it was left enabled from a prior
  // launch; harmless (and quick) if it's off.
  await ReminderService.init();
  await AudioService.init();
  runApp(OjhaPhatSigonApp(showOnboarding: !seenOnboarding));
}

class OjhaPhatSigonApp extends StatelessWidget {
  const OjhaPhatSigonApp({super.key, this.showOnboarding = true});

  /// Whether to open on the onboarding slides (first launch) or go
  /// straight to the home screen (every later launch).
  final bool showOnboarding;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B7A6E), // calm teal — easy on the eyes for a learning app
      ),
    );

    return MaterialApp(
      title: 'ChakmaPen',
      debugShowCheckedModeBanner: false,
      // fontFamilyFallback: Latin text keeps the default font; only
      // characters it lacks (the Chakma block) fall through to the bundled
      // Noto Sans Chakma, so glyphs render even on devices without a
      // Chakma system font.
      theme: theme.copyWith(
        textTheme: theme.textTheme
            .apply(fontFamilyFallback: const ['NotoSansChakma']),
        primaryTextTheme: theme.primaryTextTheme
            .apply(fontFamilyFallback: const ['NotoSansChakma']),
      ),
      home: showOnboarding ? const WelcomeScreen() : const HomeScreen(),
    );
  }
}
