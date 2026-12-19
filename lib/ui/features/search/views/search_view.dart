import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/channel.dart';
import '../../../core/widgets/channel_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../favorites/view_models/favorites_view_model.dart';
import '../../player/views/player_view.dart';
import '../view_models/search_view_model.dart';

/// Live search screen with debounced server-side channel search.
class SearchView extends ConsumerStatefulWidget {
  const SearchView({super.key});

  @override
  ConsumerState<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends ConsumerState<SearchView> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _queryController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(searchViewModelProvider.notifier).loadMore();
    }
  }

  void _openPlayer(Channel channel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerView(channel: channel),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchViewModelProvider);
    final favorites = ref.watch(favoritesViewModelProvider);
    final favoriteIds = {for (final f in favorites) f.id};

    return Scaffold(
      appBar: AppBar(title: const Text('Search Channels')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _queryController,
              textInputAction: TextInputAction.search,
              onChanged: (value) =>
                  ref.read(searchViewModelProvider.notifier).onQueryChanged(value),
              decoration: InputDecoration(
                hintText: 'Search by channel, category, country, or language...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: state.query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _queryController.clear();
                          ref.read(searchViewModelProvider.notifier).clear();
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(child: _buildResults(state, favoriteIds)),
        ],
      ),
    );
  }

  Widget _buildResults(SearchState state, Set<int> favoriteIds) {
    if (!state.hasSearched) {
      return const EmptyStateView(
        icon: Icons.search_rounded,
        title: 'Find live TV channels',
        subtitle: 'Type a channel name, genre, country code, or language.',
      );
    }

    if (state.isLoading && state.channels.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && state.channels.isEmpty) {
      return ErrorStateView(
        message: state.errorMessage!,
        onRetry: () => ref.read(searchViewModelProvider.notifier).retry(),
      );
    }

    if (state.channels.isEmpty) {
      return EmptyStateView(
        icon: Icons.tv_off_rounded,
        title: 'No matching channels',
        subtitle: 'No online channels matched "${state.query}".',
      );
    }

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: state.channels.length + (state.isLoadingMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index >= state.channels.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final channel = state.channels[index];
        return ChannelCard(
          channel: channel,
          isFavorite: favoriteIds.contains(channel.id),
          onTap: () => _openPlayer(channel),
          onToggleFavorite: () => ref
              .read(favoritesViewModelProvider.notifier)
              .toggleFavorite(channel),
        );
      },
    );
  }
}
