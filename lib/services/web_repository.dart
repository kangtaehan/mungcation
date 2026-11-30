import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_data.dart';
import 'local_repository.dart';

class WebRepository implements AppRepository {
  static const key = 'mungcation.web.app.v1';
  final SharedPreferencesAsync preferences;

  WebRepository({SharedPreferencesAsync? preferences})
    : preferences = preferences ?? SharedPreferencesAsync();

  @override
  Future<AppData> load() async {
    final raw = await preferences.getString(key);
    if (raw != null) {
      return AppData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
    // Existing browser records are returned above without replacing user data.
    // A new browser must register its own pet, just like a new mobile install.
    final initial = AppData();
    await save(initial);
    return initial;
  }

  @override
  Future<void> save(AppData data) =>
      preferences.setString(key, jsonEncode(data.toJson()));
}
