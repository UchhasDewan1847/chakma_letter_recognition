import 'package:shared_preferences/shared_preferences.dart';

import '../models/chakma_letter.dart';

/// Today's daily-goal counters for one glyph (see [ProgressStore.recordDailyAttempt]).
class DailyGoalProgress {
  const DailyGoalProgress(
      {required this.attempts, required this.matches, required this.met});

  final int attempts;
  final int matches;

  /// Whether the goal has ever been met for this glyph (permanent).
  final bool met;
}

/// A letter's mastery tier, based on lifetime match count (see
/// [ProgressStore.badgeForMatches]) — richer than a single "mastered" star.
enum MasteryBadge { none, bronze, silver, gold }

/// Remembers, per character, how often it was practiced and matched.
///
/// Backed by shared_preferences (the same tiny on-device store that
/// remembers onboarding), with two int keys per character glyph:
/// `progress_attempts_<glyph>` and `progress_matches_<glyph>`. Glyphs are
/// unique across all categories, so they make safe keys.
///
/// A character counts as "mastered" once it has been matched
/// [masteryTarget] times — enough to prove it wasn't a lucky accident,
/// small enough to feel reachable.
///
/// Separately, a same-day "daily goal" ([recordDailyAttempt]) gates
/// progression through a category's letter list: get [dailyGoalMinMatches]
/// out of [dailyGoalAttempts] tries right on one letter within a single
/// calendar day and the next letter in that category's list unlocks for
/// good (see [unlockedGlyphs]).
class ProgressStore {
  ProgressStore._(); // Not meant to be instantiated — all methods are static.

  static const masteryTarget = 3;

  // Badge tiers layer on top of masteryTarget (== bronze) purely for the
  // grid's badge icon — they don't change what "mastered" means anywhere
  // else (certificate, HomeScreen counts, the unlock grandfather clause).
  static const bronzeTarget = masteryTarget;
  static const silverTarget = 6;
  static const goldTarget = 10;

  static const dailyGoalAttempts = 10;
  static const dailyGoalMinMatches = 5;

  static String _attemptsKey(String glyph) => 'progress_attempts_$glyph';
  static String _matchesKey(String glyph) => 'progress_matches_$glyph';
  static String _dailyDateKey(String glyph) => 'progress_daily_date_$glyph';
  static String _dailyAttemptsKey(String glyph) =>
      'progress_daily_attempts_$glyph';
  static String _dailyMatchesKey(String glyph) =>
      'progress_daily_matches_$glyph';
  static String _dailyGoalMetKey(String glyph) =>
      'progress_daily_goal_met_$glyph';
  static String _legacyUnlockedKey(String glyph) =>
      'progress_legacy_unlocked_$glyph';
  static const _legacyMigrationDoneKey = 'progress_legacy_unlock_migration_done';

  static String _today(DateTime Function() now) {
    final date = now();
    return '${date.year}-${date.month}-${date.day}';
  }

  /// Records one Check tap for [glyph]; counts it as a success too when
  /// [matched] is true.
  static Future<void> recordAttempt(String glyph,
      {required bool matched}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        _attemptsKey(glyph), (prefs.getInt(_attemptsKey(glyph)) ?? 0) + 1);
    if (matched) {
      await prefs.setInt(
          _matchesKey(glyph), (prefs.getInt(_matchesKey(glyph)) ?? 0) + 1);
    }
  }

  /// How many successful matches [glyph] has so far.
  static Future<int> matchCount(String glyph) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_matchesKey(glyph)) ?? 0;
  }

  /// The subset of [letters] that reached [masteryTarget] matches.
  static Future<Set<String>> masteredGlyphs(List<ChakmaLetter> letters) async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final letter in letters)
        if ((prefs.getInt(_matchesKey(letter.glyph)) ?? 0) >= masteryTarget)
          letter.glyph,
    };
  }

  /// Lifetime match count per glyph, for badge tiers (see [badgeForMatches]).
  static Future<Map<String, int>> matchCounts(
      List<ChakmaLetter> letters) async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final letter in letters)
        letter.glyph: prefs.getInt(_matchesKey(letter.glyph)) ?? 0,
    };
  }

  /// The badge tier [matches] lifetime matches earns.
  static MasteryBadge badgeForMatches(int matches) {
    if (matches >= goldTarget) return MasteryBadge.gold;
    if (matches >= silverTarget) return MasteryBadge.silver;
    if (matches >= bronzeTarget) return MasteryBadge.bronze;
    return MasteryBadge.none;
  }

  /// Records one Check tap towards [glyph]'s daily goal. Counters reset the
  /// first time they're touched on a new calendar day. Returns `true` only
  /// on the call that newly satisfies the goal, so callers can celebrate an
  /// unlock exactly once; once met, the goal stays met and further calls are
  /// a no-op that returns `false`.
  ///
  /// [now] exists only so tests can simulate a day rolling over — production
  /// callers should leave it at the default.
  static Future<bool> recordDailyAttempt(String glyph,
      {required bool matched, DateTime Function() now = DateTime.now}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_dailyGoalMetKey(glyph)) ?? false) return false;

    final today = _today(now);
    var attempts = prefs.getInt(_dailyAttemptsKey(glyph)) ?? 0;
    var matches = prefs.getInt(_dailyMatchesKey(glyph)) ?? 0;
    if (prefs.getString(_dailyDateKey(glyph)) != today) {
      attempts = 0;
      matches = 0;
      await prefs.setString(_dailyDateKey(glyph), today);
    }

    attempts += 1;
    if (matched) matches += 1;
    await prefs.setInt(_dailyAttemptsKey(glyph), attempts);
    await prefs.setInt(_dailyMatchesKey(glyph), matches);

    final justMet =
        attempts >= dailyGoalAttempts && matches >= dailyGoalMinMatches;
    if (justMet) await prefs.setBool(_dailyGoalMetKey(glyph), true);
    return justMet;
  }

  /// Whether [glyph]'s daily goal has ever been met (permanent).
  static Future<bool> dailyGoalMet(String glyph) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_dailyGoalMetKey(glyph)) ?? false;
  }

  /// Today's attempt/match counters for [glyph], for the in-practice
  /// progress readout. Stale (yesterday-or-older) counters read as 0/0
  /// without touching storage — only [recordDailyAttempt] rolls them over.
  static Future<DailyGoalProgress> todaysDailyProgress(String glyph,
      {DateTime Function() now = DateTime.now}) async {
    final prefs = await SharedPreferences.getInstance();
    final met = prefs.getBool(_dailyGoalMetKey(glyph)) ?? false;
    if (prefs.getString(_dailyDateKey(glyph)) != _today(now)) {
      return DailyGoalProgress(attempts: 0, matches: 0, met: met);
    }
    return DailyGoalProgress(
      attempts: prefs.getInt(_dailyAttemptsKey(glyph)) ?? 0,
      matches: prefs.getInt(_dailyMatchesKey(glyph)) ?? 0,
      met: met,
    );
  }

  /// One-time migration for installs that already had practice history
  /// before this progression-lock feature shipped: snapshots which glyphs
  /// already had attempts recorded, so pre-existing progress doesn't
  /// suddenly look locked. Must run once at app startup (see `main.dart`),
  /// before [unlockedGlyphs] is ever evaluated — every call after the first
  /// is a no-op. Deliberately a one-time snapshot rather than a live check:
  /// checking the live attempts counter would grandfather in every brand
  /// new attempt too (the very bug this migration replaced), since
  /// [recordAttempt] bumps that same counter on every Check tap.
  static Future<void> migrateLegacyUnlocks(List<ChakmaLetter> allLetters) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_legacyMigrationDoneKey) ?? false) return;
    for (final letter in allLetters) {
      if ((prefs.getInt(_attemptsKey(letter.glyph)) ?? 0) > 0) {
        await prefs.setBool(_legacyUnlockedKey(letter.glyph), true);
      }
    }
    await prefs.setBool(_legacyMigrationDoneKey, true);
  }

  /// The subset of [letters] currently unlocked: the first letter always
  /// is; a later letter unlocks once the one before it in the list has met
  /// its daily goal.
  ///
  /// Grandfather clause: a letter also counts as unlocked if it (or the one
  /// before it) already had attempts recorded as of [migrateLegacyUnlocks]'s
  /// one-time snapshot — this feature shipped after the app was already in
  /// use with free navigation, so pre-existing progress must not suddenly
  /// look locked.
  static Future<Set<String>> unlockedGlyphs(
      List<ChakmaLetter> letters) async {
    final prefs = await SharedPreferences.getInstance();
    bool legacyUnlocked(String glyph) =>
        prefs.getBool(_legacyUnlockedKey(glyph)) ?? false;
    bool goalMet(String glyph) =>
        prefs.getBool(_dailyGoalMetKey(glyph)) ?? false;

    final unlocked = <String>{};
    for (var i = 0; i < letters.length; i++) {
      final glyph = letters[i].glyph;
      final isUnlocked = i == 0 ||
          goalMet(letters[i - 1].glyph) ||
          legacyUnlocked(letters[i - 1].glyph) ||
          legacyUnlocked(glyph);
      if (isUnlocked) unlocked.add(glyph);
    }
    return unlocked;
  }
}
