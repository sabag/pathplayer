import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/recent_play.dart';

/// Persists the "recently played" shortcut list as a JSON array in the
/// platform preferences store.
///
/// This is deliberately not kept in the secure keychain: the entries are not
/// secrets, and they intentionally survive a logout so the same device can
/// reuse them after switching Jellyfin accounts.
class RecentPlaysStore {
  const RecentPlaysStore();

  static const _key = 'recent_plays_v1';

  /// Maximum number of entries kept in the list.
  static const maxEntries = 15;

  /// Reads the persisted entries. Returns an empty list when nothing has been
  /// saved or the stored data is unreadable, so a corrupt value can never block
  /// startup.
  Future<List<RecentPlay>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RecentPlay.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Persists [entries], replacing any previously stored list.
  Future<void> save(List<RecentPlay> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(entries.map((entry) => entry.toJson()).toList());
    await prefs.setString(_key, encoded);
  }
}
