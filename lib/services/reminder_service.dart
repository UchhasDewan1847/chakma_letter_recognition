import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const _enabledKey = 'reminder_enabled';
const _hourKey = 'reminder_hour';
const _minuteKey = 'reminder_minute';
const _notificationId = 1;

/// A once-a-day local reminder nudging the user toward today's daily goal.
///
/// It's a single fixed, generic message scheduled ahead of time via
/// flutter_local_notifications' repeating `zonedSchedule`. It cannot check
/// "did they already finish today's goal?" at the moment it actually fires
/// — that would need a background task the OS runs on its own schedule,
/// which is much heavier machinery than a simple nudge warrants here. So
/// it may remind someone who already practiced today; that's an accepted
/// trade-off, not a bug to chase.
class ReminderService {
  ReminderService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  /// Sets up the plugin and the device's real timezone (so the reminder
  /// fires at the chosen wall-clock time even in half-hour-offset zones),
  /// then re-schedules if the reminder was left enabled from a prior
  /// launch. Call once, early in main().
  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Unrecognised zone name — falls back to timezone's default (UTC),
      // so the reminder still fires, just possibly at the wrong local hour.
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    if (await isEnabled()) {
      await _schedule(await time());
    }
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  /// The reminder's chosen time of day (default 7 PM).
  static Future<TimeOfDay> time() async {
    final prefs = await SharedPreferences.getInstance();
    return TimeOfDay(
      hour: prefs.getInt(_hourKey) ?? 19,
      minute: prefs.getInt(_minuteKey) ?? 0,
    );
  }

  /// Requests notification permission (Android 13+ / iOS) and, if granted,
  /// turns the reminder on and schedules it for [time]. Returns whether it
  /// ended up enabled — `false` means permission was denied.
  static Future<bool> enable(TimeOfDay time) async {
    if (!await _requestPermission()) return false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    await prefs.setInt(_hourKey, time.hour);
    await prefs.setInt(_minuteKey, time.minute);
    await _schedule(time);
    return true;
  }

  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await _plugin.cancel(id: _notificationId);
  }

  static Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return granted ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return granted ?? false;
    }
    return true;
  }

  static Future<void> _schedule(TimeOfDay time) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, time.hour, time.minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _notificationId,
      title: 'Time to practice!',
      body:
          "Today's Chakma goal is waiting — a few minutes keeps your streak alive.",
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_goal_reminder',
          'Daily practice reminder',
          channelDescription: 'A once-a-day nudge to finish today\'s goal.',
          importance: Importance.defaultImportance,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // Repeats daily at this time instead of firing once.
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
