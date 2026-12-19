import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../domain/models/channel.dart';
import '../../../core/widgets/channel_card.dart';
import '../../../core/widgets/server_settings_dialog.dart';
import '../../../core/widgets/state_views.dart';
import '../../favorites/view_models/favorites_view_model.dart';
import '../../player/views/player_view.dart';
import '../view_models/home_view_model.dart';

/// Main catalog screen with category tabs, country filter, and live channel list.
class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      ref.read(homeViewModelProvider.notifier).loadMore();
    }
  }

  void _openPlayer(Channel channel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerView(channel: channel),
      ),
    );
  }

  Future<void> _openServerSettings() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const ServerSettingsDialog(),
    );
  }

  Future<void> _openCountryPicker(
    List<String> countries,
    String? selectedCountry,
  ) async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    Text(
                      'Filter by Country',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const Spacer(),
                    if (selectedCountry != null)
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(''),
                        child: const Text('Clear'),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      title: const Text('All Countries'),
                      trailing: selectedCountry == null
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.of(ctx).pop(''),
                    ),
                    for (final code in countries)
                      ListTile(
                        title: Text(code),
                        trailing: selectedCountry == code
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => Navigator.of(ctx).pop(code),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    if (chosen == null) return;
    await ref
        .read(homeViewModelProvider.notifier)
        .selectCountry(chosen.isEmpty ? null : chosen);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(homeViewModelProvider);
    final favorites = ref.watch(favoritesViewModelProvider);
    final favoriteIds = {for (final f in favorites) f.id};

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'LIVE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'LiveTV',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          if (state.countries.isNotEmpty)
            TextButton.icon(
              onPressed: () =>
                  _openCountryPicker(state.countries, state.selectedCountry),
              icon: const Icon(Icons.public_rounded, size: 18),
              label: Text(state.selectedCountry ?? 'All'),
            ),
          IconButton(
            onPressed: _openServerSettings,
            tooltip: 'Backend Server Settings',
            icon: const Icon(Icons.dns_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.categories.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: state.categories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    final selected = state.selectedCategorySlug == null;
                    return ChoiceChip(
                      label: const Text('All'),
                      selected: selected,
                      onSelected: (_) => ref
                          .read(homeViewModelProvider.notifier)
                          .selectCategory(null),
                    );
                  }
                  final category = state.categories[index - 1];
                  final selected = state.selectedCategorySlug == category.slug;
                  return ChoiceChip(
                    label: Text(
                      '${category.name} (${category.onlineChannelCount})',
                    ),
                    selected: selected,
                    onSelected: (_) => ref
                        .read(homeViewModelProvider.notifier)
                        .selectCategory(category.slug),
                  );
                },
              ),
            ),
          Expanded(
            child: _buildBody(state, favoriteIds),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(HomeState state, Set<int> favoriteIds) {
    if (state.isLoading && state.channels.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && state.channels.isEmpty) {
      return ErrorStateView(
        message: state.errorMessage!,
        onRetry: () => ref.read(homeViewModelProvider.notifier).loadInitial(),
        secondaryLabel: 'Server URL',
        onSecondaryAction: _openServerSettings,
      );
    }

    if (state.channels.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(homeViewModelProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.6,
              child: EmptyStateView(
                icon: Icons.live_tv_rounded,
                title: 'No online channels found',
                subtitle:
                    'Try changing your category or country filter, or run sync_streams on the backend.',
                actionLabel: 'Refresh',
                onAction: () =>
                    ref.read(homeViewModelProvider.notifier).refresh(),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(homeViewModelProvider.notifier).refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 680;
          final crossAxisCount = constraints.maxWidth >= 1020 ? 3 : 2;

          if (!isWide) {
            return ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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

          return GridView.builder(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 92,
            ),
            itemCount: state.channels.length + (state.isLoadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= state.channels.length) {
                return const Center(child: CircularProgressIndicator());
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
        },
      ),
    );
  }
}
