import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/channel.dart';
import '../../../../providers/core_providers.dart';

/// Manages locally persisted favorite channels and keeps status fresh.
class FavoritesViewModel extends Notifier<List<Channel>> {
  @override
  List<Channel> build() {
    final repo = ref.watch(favoritesRepositoryProvider);
    return repo.getFavorites();
  }

  bool isFavorite(int channelId) {
    return state.any((ch) => ch.id == channelId);
  }

  Future<void> toggleFavorite(Channel channel) async {
    final repo = ref.read(favoritesRepositoryProvider);
    state = await repo.toggleFavorite(channel);
  }

  Future<void> markChannelOffline(int channelId) async {
    if (!state.any((ch) => ch.id == channelId)) {
      return;
    }
    final updated = state
        .map((ch) => ch.id == channelId ? ch.copyWith(isOnline: false) : ch)
        .toList();
    final repo = ref.read(favoritesRepositoryProvider);
    state = await repo.replaceFavorites(updated);
  }

  Future<void> refreshStatuses() async {
    if (state.isEmpty) {
      return;
    }
    final channelRepo = ref.read(channelRepositoryProvider);
    final favRepo = ref.read(favoritesRepositoryProvider);
    final ids = state.map((ch) => ch.id).toList();
    final response = await channelRepo.getChannels(
      ids: ids,
      pageSize: ids.length.clamp(1, 100),
    );
    final byId = {for (final ch in response.results) ch.id: ch};
    final merged = state.map((ch) => byId[ch.id] ?? ch).toList();
    state = await favRepo.replaceFavorites(merged);
  }
}

final favoritesViewModelProvider =
    NotifierProvider<FavoritesViewModel, List<Channel>>(
  FavoritesViewModel.new,
);
