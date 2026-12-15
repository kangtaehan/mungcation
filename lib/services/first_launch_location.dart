import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'walk_session.dart';

/// Per-install prompt attempt only. OS permissions remain the source of truth;
/// no coordinates or permission grants are written to preferences/backups.
class FirstLaunchLocation {
  static const key = 'mungcation.location.first_launch_requested.v1';
  final bool enabled;
  final SharedPreferencesAsync? _providedPreferences;
  late final SharedPreferencesAsync preferences =
      _providedPreferences ?? SharedPreferencesAsync();
  Future<void>? _request;
  FirstLaunchLocation({bool? enabled, SharedPreferencesAsync? preferences})
    : enabled = enabled ?? (!kIsWeb && (Platform.isAndroid || Platform.isIOS)),
      _providedPreferences = preferences;
  Future<void> requestOnce(WalkSession session) => _request ??= _run(session);
  Future<void> _run(WalkSession session) async {
    if (!enabled) return;
    try {
      if (await preferences.getBool(key) == true) return;
    } catch (_) {}
    // Foreground-only permission; background tracking remains a separate opt-in.
    await session.locate();
    try {
      await preferences.setBool(key, true);
    } catch (_) {}
  }
}
