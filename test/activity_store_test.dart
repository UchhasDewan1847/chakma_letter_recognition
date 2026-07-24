import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ojha_phat_sigon/services/activity_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final day1 = DateTime(2026, 7, 20);
  final day2 = DateTime(2026, 7, 21); // consecutive
  final day4 = DateTime(2026, 7, 23); // skips day3 — breaks the streak

  test('streak grows on consecutive days and only counts once per day',
      () async {
    await ActivityStore.recordCheck(now: () => day1);
    expect(await ActivityStore.currentStreak(now: () => day1), 1);

    // A second check the same day doesn't double-count.
    await ActivityStore.recordCheck(now: () => day1);
    expect(await ActivityStore.currentStreak(now: () => day1), 1);

    await ActivityStore.recordCheck(now: () => day2);
    expect(await ActivityStore.currentStreak(now: () => day2), 2);
  });

  test('a missed day breaks the streak', () async {
    await ActivityStore.recordCheck(now: () => day1);
    await ActivityStore.recordCheck(now: () => day2);

    // Reading on day4 (day3 was skipped) shows the streak as broken...
    expect(await ActivityStore.currentStreak(now: () => day4), 0);

    // ...and the next check starts a fresh streak of 1, not 3.
    await ActivityStore.recordCheck(now: () => day4);
    expect(await ActivityStore.currentStreak(now: () => day4), 1);
  });

  test('recentActivity reports per-day check counts, oldest first', () async {
    await ActivityStore.recordCheck(now: () => day1);
    await ActivityStore.recordCheck(now: () => day1);
    await ActivityStore.recordCheck(now: () => day2);

    final activity =
        await ActivityStore.recentActivity(days: 3, now: () => day2);
    final entries = activity.entries.toList();

    expect(entries.length, 3);
    expect(entries[0].value, 0); // day before day1
    expect(entries[1].value, 2); // day1
    expect(entries[2].value, 1); // day2 (today)
  });
}
