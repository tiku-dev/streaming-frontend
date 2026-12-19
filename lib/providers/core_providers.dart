import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../data/repositories/channel_repository.dart';
import '../data/repositories/favorites_repository.dart';
import '../data/services/channel_api_service.dart';
import '../data/services/local_storage_service.dart';

/// Must be overridden in ProviderScope in main() with an initialized instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  ),
);

final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LocalStorageService(preferences: prefs);
});

class ServerUrlNotifier extends Notifier<String> {
  @override
  String build() {
    final storage = ref.watch(localStorageServiceProvider);
    return storage.getCustomServerUrl() ?? AppConfig.defaultApiBaseUrl;
  }

  Future<void> setServerUrl(String url) async {
    final storage = ref.read(localStorageServiceProvider);
    final normalized = ApiClient.normalizeBaseUrl(url);
    await storage.setCustomServerUrl(normalized);
    state = normalized;
  }

  Future<void> resetToDefault() async {
    final storage = ref.read(localStorageServiceProvider);
    await storage.setCustomServerUrl(null);
    state = AppConfig.defaultApiBaseUrl;
  }
}

final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(
  ServerUrlNotifier.new,
);

final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(serverUrlProvider);
  return ApiClient.createDio(baseUrl);
});

final channelApiServiceProvider = Provider<ChannelApiService>((ref) {
  final dio = ref.watch(dioProvider);
  return ChannelApiService(dio: dio);
});

final channelRepositoryProvider = Provider<ChannelRepository>((ref) {
  final apiService = ref.watch(channelApiServiceProvider);
  return ChannelRepository(apiService: apiService);
});

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return FavoritesRepository(storage: storage);
});
