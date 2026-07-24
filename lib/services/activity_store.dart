import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const _logKey = 'activity_log'; // JSON: {"yyyy-M-d": checksThatDay}
const _streakCurrentKey = 'streak_current';
const _streakLongestKey = 'streak_longest';
const _streakLastDateKey = 'streak_last_date';

/// Tracks day-by-day practice activity: a consecutive-day streak (shown on
/// [HomeScreen]) and a per-day check count (the [ActivityHeatmap] on
/// [ProfileScreen]). Both are driven by one write per Check tap
/// ([recordCheck]), called from [PracticeScreen] alongside [ProgressStore]'s
/// own recording.
class ActivityStore {
  ActivityStore._();

  static String _dateKey(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  static Map<String, int> _decodeLog(String? raw) {
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((key, value) => MapEntry(key, value as int));
  }

  /// Records one practice Check for today: bumps today's count in the
  /// activity log and extends (or restarts) the day streak.
  static Future<void> recordCheck(
      {DateTime Function() now = DateTime.now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now();
    final todayKey = _dateKey(today);

    final log = _decodeLog(prefs.getString(_logKey));
    log[todayKey] = (log[todayKey] ?? 0) + 1;
    await prefs.setString(_logKey, jsonEncode(log));

    final lastDateStr = prefs.getString(_streakLastDateKey);
    if (lastDateStr == todayKey) return; // Already counted today.

    final wasYesterday = lastDateStr != null &&
        _dateKey(today.subtract(const Duration(days: 1))) == lastDateStr;
    final current =
        wasYesterday ? (prefs.getInt(_streakCurrentKey) ?? 0) + 1 : 1;
    await prefs.setInt(_streakCurrentKey, current);
    await prefs.setString(_streakLastDateKey, todayKey);

    final longest = prefs.getInt(_streakLongestKey) ?? 0;
    if (current > longest) await prefs.setInt(_streakLongestKey, current);
  }

  /// The current consecutive-day streak. Reads as 0 once a day has been
  /// missed — a lapsed streak isn't written back to storage, it's just
  /// treated as broken until the next [recordCheck] starts a fresh one.
  static Future<int> currentStreak(
      {DateTime Function() now = DateTime.now}) async {
    final prefs = await SharedPreferences.getInstance();
    final lastDateStr = prefs.getString(_streakLastDateKey);
    if (lastDateStr == null) return 0;

    final today = now();
    final todayKey = _dateKey(today);
    final yesterdayKey = _dateKey(today.subtract(const Duration(days: 1)));
    if (lastDateStr != todayKey && lastDateStr != yesterdayKey) return 0;

    return prefs.getInt(_streakCurrentKey) ?? 0;
  }

  /// Per-day check counts for the last [days] days (today included),
  /// oldest first — feeds the activity heatmap.
  static Future<Map<DateTime, int>> recentActivity(
      {int days = 119, DateTime Function() now = DateTime.now}) async {
    final prefs = await SharedPreferences.getInstance();
    final log = _decodeLog(prefs.getString(_logKey));
    final today = now();
    final start = DateTime(today.year, today.month, today.day);

    return {
      for (var i = days - 1; i >= 0; i--)
        start.subtract(Duration(days: i)):
            log[_dateKey(start.subtract(Duration(days: i)))] ?? 0,
    };
  }
}
