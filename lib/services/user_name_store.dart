import 'package:shared_preferences/shared_preferences.dart';

const _nameKey = 'user_display_name';

/// The user's own name, typed once during onboarding (or later from
/// [ProfileScreen]) so it can go on the mastery certificate. No account,
/// no sign-in, no server — just a string in shared_preferences.
class UserNameStore {
  UserNameStore._();

  static Future<String?> name() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_nameKey);
  }

  static Future<void> setName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, name);
  }
}
