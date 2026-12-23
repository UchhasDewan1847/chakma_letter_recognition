import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ojha_phat_sigon/models/chakma_letter.dart';
import 'package:ojha_phat_sigon/services/progress_store.dart';

void main() {
  // shared_preferences talks to the OS through a platform channel; this
  // swaps in an in-memory fake so the tests need no device.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final kaa = chakmaConsonants.first; // 𑄇 "kaa"

  test('a character is mastered after masteryTarget matches', () async {
    for (var i = 0; i < ProgressStore.masteryTarget; i++) {
      expect(await ProgressStore.masteredGlyphs(chakmaConsonants), isEmpty,
          reason: 'not mastered before match ${i + 1}');
      await ProgressStore.recordAttempt(kaa.glyph, matched: true);
    }

    expect(await ProgressStore.masteredGlyphs(chakmaConsonants), {kaa.glyph});
    expect(await ProgressStore.matchCount(kaa.glyph),
        ProgressStore.masteryTarget);
  });

  test('failed attempts never count towards mastery', () async {
    for (var i = 0; i < ProgressStore.masteryTarget * 2; i++) {
      await ProgressStore.recordAttempt(kaa.glyph, matched: false);
    }

    expect(await ProgressStore.matchCount(kaa.glyph), 0);
    expect(await ProgressStore.masteredGlyphs(chakmaConsonants), isEmpty);
  });

  test('mastery is tracked per character', () async {
    final khaa = chakmaConsonants[1];
    for (var i = 0; i < ProgressStore.masteryTarget; i++) {
      await ProgressStore.recordAttempt(kaa.glyph, matched: true);
    }
    await ProgressStore.recordAttempt(khaa.glyph, matched: true);

    expect(await ProgressStore.masteredGlyphs(chakmaConsonants), {kaa.glyph});
  });

  group('daily goal', () {
    final day1 = DateTime(2026, 7, 20);
    final day2 = DateTime(2026, 7, 21);

    test('is met at 5/10 correct in one day and reported only once', () async {
      for (var i = 0; i < 4; i++) {
        expect(
            await ProgressStore.recordDailyAttempt(kaa.glyph,
                matched: true, now: () => day1),
            isFalse);
      }
      for (var i = 0; i < 5; i++) {
        expect(
            await ProgressStore.recordDailyAttempt(kaa.glyph,
                matched: false, now: () => day1),
            isFalse);
      }
      // 10th attempt: 4 correct so far is short of 5 — not met yet.
      expect(
          await ProgressStore.recordDailyAttempt(kaa.glyph,
              matched: false, now: () => day1),
          isFalse);
      expect(await ProgressStore.dailyGoalMet(kaa.glyph), isFalse);

      // An 11th attempt, now correct, tips it to 5/11 — still met.
      expect(
          await ProgressStore.recordDailyAttempt(kaa.glyph,
              matched: true, now: () => day1),
          isTrue);
      expect(await ProgressStore.dailyGoalMet(kaa.glyph), isTrue);

      // Already met — further calls are a no-op.
      expect(
          await ProgressStore.recordDailyAttempt(kaa.glyph,
              matched: true, now: () => day2),
          isFalse);
    });

    test('counters reset on a new calendar day', () async {
      for (var i = 0; i < 3; i++) {
        await ProgressStore.recordDailyAttempt(kaa.glyph,
            matched: true, now: () => day1);
      }
      var progress =
          await ProgressStore.todaysDailyProgress(kaa.glyph, now: () => day1);
      expect(progress.attempts, 3);
      expect(progress.matches, 3);

      // Reading on a later day without recording shows 0/0 (no mutation).
      progress =
          await ProgressStore.todaysDailyProgress(kaa.glyph, now: () => day2);
      expect(progress.attempts, 0);
      expect(progress.matches, 0);

      // Recording on the new day starts a fresh count, not 3+1.
      await ProgressStore.recordDailyAttempt(kaa.glyph,
          matched: true, now: () => day2);
      progress =
          await ProgressStore.todaysDailyProgress(kaa.glyph, now: () => day2);
      expect(progress.attempts, 1);
      expect(progress.matches, 1);
    });
  });

  group('unlockedGlyphs', () {
    test('only the first letter starts unlocked', () async {
      final unlocked = await ProgressStore.unlockedGlyphs(chakmaConsonants);
      expect(unlocked, {chakmaConsonants.first.glyph});
    });

    test('meeting a letter\'s daily goal unlocks the next one', () async {
      final khaa = chakmaConsonants[1];
      for (var i = 0; i < 5; i++) {
        await ProgressStore.recordDailyAttempt(kaa.glyph, matched: true);
      }
      for (var i = 0; i < 5; i++) {
        await ProgressStore.recordDailyAttempt(kaa.glyph, matched: false);
      }
      expect(await ProgressStore.dailyGoalMet(kaa.glyph), isTrue);

      final unlocked = await ProgressStore.unlockedGlyphs(chakmaConsonants);
      expect(unlocked, {kaa.glyph, khaa.glyph});
      // The third letter is still locked.
      expect(unlocked.contains(chakmaConsonants[2].glyph), isFalse);
    });

    test('pre-existing attempts grandfather a letter as unlocked', () async {
      final khaa = chakmaConsonants[1];
      // Simulates progress recorded before this feature existed: no daily
      // goal was ever met, but the letter was already practiced — then the
      // app starts up and runs the one-time migration, same as main() does.
      await ProgressStore.recordAttempt(khaa.glyph, matched: false);
      await ProgressStore.migrateLegacyUnlocks(chakmaConsonants);

      final unlocked = await ProgressStore.unlockedGlyphs(chakmaConsonants);
      expect(unlocked.contains(khaa.glyph), isTrue);
    });

    test(
        'a fresh attempt after migration has already run does not unlock '
        'the next letter', () async {
      final khaa = chakmaConsonants[1];
      // The migration has already run (as it would on every real launch,
      // from main()) and found no pre-existing history.
      await ProgressStore.migrateLegacyUnlocks(chakmaConsonants);

      // Now the player makes their very first attempt on "kaa" — this must
      // not instantly unlock "khaa"; only meeting kaa's daily goal should.
      await ProgressStore.recordAttempt(kaa.glyph, matched: true);
      await ProgressStore.recordDailyAttempt(kaa.glyph, matched: true);

      final unlocked = await ProgressStore.unlockedGlyphs(chakmaConsonants);
      expect(unlocked.contains(khaa.glyph), isFalse);
    });
  });

  group('badge tiers', () {
    test('escalate from none through bronze, silver, to gold', () {
      expect(ProgressStore.badgeForMatches(0), MasteryBadge.none);
      expect(ProgressStore.badgeForMatches(ProgressStore.bronzeTarget - 1),
          MasteryBadge.none);
      expect(ProgressStore.badgeForMatches(ProgressStore.bronzeTarget),
          MasteryBadge.bronze);
      expect(ProgressStore.badgeForMatches(ProgressStore.silverTarget - 1),
          MasteryBadge.bronze);
      expect(ProgressStore.badgeForMatches(ProgressStore.silverTarget),
          MasteryBadge.silver);
      expect(ProgressStore.badgeForMatches(ProgressStore.goldTarget - 1),
          MasteryBadge.silver);
      expect(ProgressStore.badgeForMatches(ProgressStore.goldTarget),
          MasteryBadge.gold);
    });

    test('matchCounts reports lifetime matches per glyph', () async {
      final khaa = chakmaConsonants[1];
      await ProgressStore.recordAttempt(kaa.glyph, matched: true);
      await ProgressStore.recordAttempt(kaa.glyph, matched: true);
      await ProgressStore.recordAttempt(khaa.glyph, matched: false);

      final counts = await ProgressStore.matchCounts(chakmaConsonants);
      expect(counts[kaa.glyph], 2);
      expect(counts[khaa.glyph], 0);
    });
  });
}
