import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/channel.dart';
import '../../../core/widgets/channel_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../player/views/player_view.dart';
import '../view_models/favorites_view_model.dart';

/// Displays locally pinned favorite channels with one-tap playback and removal.
class FavoritesView extends ConsumerWidget {
  const FavoritesView({super.key, this.onBrowseRequested});

  final VoidCallback? onBrowseRequested;

  void _openPlayer(BuildContext context, Channel channel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerView(channel: channel),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorites'),
        actions: [
          if (favorites.isNotEmpty)
            IconButton(
              tooltip: 'Refresh channel status',
              onPressed: () async {
                try {
                  await ref
                      .read(favoritesViewModelProvider.notifier)
                      .refreshStatuses();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not refresh channel statuses.'),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.sync_rounded),
            ),
        ],
      ),
      body: favorites.isEmpty
          ? EmptyStateView(
              icon: Icons.favorite_border_rounded,
              title: 'No favorite channels yet',
              subtitle:
                  'Tap the heart icon on any live channel to pin it here for quick access.',
              actionLabel: onBrowseRequested != null ? 'Browse Channels' : null,
              onAction: onBrowseRequested,
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: favorites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final channel = favorites[index];
                return ChannelCard(
                  channel: channel,
                  isFavorite: true,
                  onTap: () => _openPlayer(context, channel),
                  onToggleFavorite: () => ref
                      .read(favoritesViewModelProvider.notifier)
                      .toggleFavorite(channel),
                );
              },
            ),
    );
  }
}
