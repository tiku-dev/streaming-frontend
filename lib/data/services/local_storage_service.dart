import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/channel.dart';

/// Local key-value storage wrapper backed by SharedPreferences.
class LocalStorageService {
  const LocalStorageService({required SharedPreferences preferences})
      : _prefs = preferences;

  static const String _favoritesKey = 'favorite_channels_v1';
  static const String _serverUrlKey = 'api_base_url_override_v1';

  final SharedPreferences _prefs;

  String? getCustomServerUrl() {
    final value = _prefs.getString(_serverUrlKey)?.trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }

  Future<void> setCustomServerUrl(String? url) async {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _prefs.remove(_serverUrlKey);
      return;
    }
    await _prefs.setString(_serverUrlKey, trimmed);
  }

  List<Channel> loadFavorites() {
    final raw = _prefs.getString(_favoritesKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Channel.fromJson)
          .toList();
    } on FormatException {
      return const [];
    }
  }

  Future<void> saveFavorites(List<Channel> channels) async {
    final encoded = jsonEncode(channels.map((c) => c.toJson()).toList());
    await _prefs.setString(_favoritesKey, encoded);
  }
}
