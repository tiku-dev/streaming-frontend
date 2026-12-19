import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/channel.dart';
import '../../../../domain/models/sport_event.dart';
import '../../../../providers/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../favorites/view_models/favorites_view_model.dart';
import '../../player/views/player_view.dart';
import '../view_models/sports_view_model.dart';

/// Live & upcoming sports matches screen where tapping an event opens selectable channels.
class SportsView extends ConsumerStatefulWidget {
  const SportsView({super.key});

  @override
  ConsumerState<SportsView> createState() => _SportsViewState();
}

class _SportsViewState extends ConsumerState<SportsView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      ref.read(sportsViewModelProvider.notifier).loadMore();
    }
  }

  Future<void> _openEventChannels(SportEvent event) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _EventChannelsSheet(
        event: event,
        onSelectChannel: (channel, allChannels) {
          Navigator.of(ctx).pop();
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PlayerView(
                channel: channel,
                eventTitle: event.title,
                alternateChannels: allChannels,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sportsViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Text(
              'Live Sports',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(width: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.all(Radius.circular(6)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                child: Text(
                  'Next 24h',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (state.isRefreshingSync)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Refresh sports events',
              onPressed: () =>
                  ref.read(sportsViewModelProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (val) =>
                  ref.read(sportsViewModelProvider.notifier).onSearchChanged(val),
              decoration: InputDecoration(
                hintText: 'Search matches (e.g. Real Madrid vs Barcelona)...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: state.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(sportsViewModelProvider.notifier)
                              .onSearchChanged('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ChoiceChip(
                  label: const Text('Live & Next 24h'),
                  selected: state.selectedStatus == null,
                  onSelected: (_) => ref
                      .read(sportsViewModelProvider.notifier)
                      .selectStatus(null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Live Now'),
                  selected: state.selectedStatus == 'live',
                  onSelected: (_) => ref
                      .read(sportsViewModelProvider.notifier)
                      .selectStatus('live'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Upcoming (24h)'),
                  selected: state.selectedStatus == 'upcoming',
                  onSelected: (_) => ref
                      .read(sportsViewModelProvider.notifier)
                      .selectStatus('upcoming'),
                ),
                for (final sport in state.sports) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(sport),
                    selected: state.selectedSport == sport,
                    onSelected: (_) {
                      final next = state.selectedSport == sport ? null : sport;
                      ref
                          .read(sportsViewModelProvider.notifier)
                          .selectSport(next);
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (state.leagues.isNotEmpty) ...[
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: const Text('All Leagues'),
                    selected: state.selectedLeague == null,
                    onSelected: (_) => ref
                        .read(sportsViewModelProvider.notifier)
                        .selectLeague(null),
                  ),
                  for (final league in state.leagues) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(league),
                      selected: state.selectedLeague == league,
                      onSelected: (_) {
                        final next =
                            state.selectedLeague == league ? null : league;
                        ref
                            .read(sportsViewModelProvider.notifier)
                            .selectLeague(next);
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (state.syncWarning != null && state.syncWarning!.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                state.syncWarning!,
                style: const TextStyle(
                  color: Colors.amberAccent,
                  fontSize: 12,
                ),
              ),
            ),
          Expanded(child: _buildBody(state)),
        ],
      ),
    );
  }

  Widget _buildBody(SportsState state) {
    if (state.isLoading && state.events.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.errorMessage != null && state.events.isEmpty) {
      return ErrorStateView(
        message: state.errorMessage!,
        onRetry: () => ref.read(sportsViewModelProvider.notifier).refresh(),
      );
    }

    if (state.events.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(sportsViewModelProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.55,
              child: EmptyStateView(
                icon: Icons.sports_soccer_rounded,
                title: 'No live or next-24h matches found',
                subtitle:
                    'Tap refresh to pull live and 24-hour fixtures or clear active filters.',
                actionLabel: 'Refresh',
                onAction: () {
                  _searchController.clear();
                  ref.read(sportsViewModelProvider.notifier).clearFilters();
                },
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(sportsViewModelProvider.notifier).refresh(),
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        itemCount: state.events.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index >= state.events.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final event = state.events[index];
          return _SportEventCard(
            event: event,
            onTap: () => _openEventChannels(event),
          );
        },
      ),
    );
  }
}

class _SportEventCard extends StatelessWidget {
  const _SportEventCard({required this.event, required this.onTap});

  final SportEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLive = event.isLive;
    final hasTeams = event.homeTeam.isNotEmpty && event.awayTeam.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isLive
                          ? AppTheme.accent
                          : AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isLive ? 'LIVE' : 'UPCOMING',
                      style: TextStyle(
                        color: isLive ? Colors.white : AppTheme.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      event.league,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (event.statusDetail.isNotEmpty)
                    Text(
                      event.statusDetail,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (hasTeams) ...[
                _TeamRow(
                  name: event.homeTeam,
                  logoUrl: event.homeLogo,
                  score: isLive ? event.homeScore : '',
                ),
                const SizedBox(height: 8),
                _TeamRow(
                  name: event.awayTeam,
                  logoUrl: event.awayLogo,
                  score: isLive ? event.awayScore : '',
                ),
              ] else
                Text(
                  event.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final net in event.broadcastNames.take(2))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              net,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isLive) ...[
                        const Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'No stream yet',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ] else if (event.channelCount > 0) ...[
                        const Icon(
                          Icons.live_tv_rounded,
                          size: 15,
                          color: AppTheme.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${event.channelCount} live ${event.channelCount == 1 ? 'stream' : 'streams'}',
                          style: const TextStyle(
                            color: AppTheme.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ] else ...[
                        const Icon(
                          Icons.tv_off_rounded,
                          size: 15,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'No live stream',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.name,
    required this.logoUrl,
    required this.score,
  });

  final String name;
  final String logoUrl;
  final String score;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppTheme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: logoUrl.isEmpty
              ? Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'T',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                )
              : CachedNetworkImage(
                  imageUrl: logoUrl,
                  fit: BoxFit.contain,
                  errorWidget: (_, _, _) => const Icon(
                    Icons.shield_outlined,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (score.isNotEmpty)
          Text(
            score,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    );
  }
}

class _EventChannelsSheet extends ConsumerStatefulWidget {
  const _EventChannelsSheet({
    required this.event,
    required this.onSelectChannel,
  });

  final SportEvent event;
  final void Function(Channel channel, List<EventChannelOption> allChannels)
      onSelectChannel;

  @override
  ConsumerState<_EventChannelsSheet> createState() =>
      _EventChannelsSheetState();
}

class _EventChannelsSheetState extends ConsumerState<_EventChannelsSheet> {
  late Future<SportEvent> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = ref
        .read(channelRepositoryProvider)
        .getSportEventDetail(widget.event.id);
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesViewModelProvider);
    final favoriteIds = {for (final c in favorites) c.id};

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.58,
      minChildSize: 0.35,
      maxChildSize: 0.88,
      builder: (context, scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.event.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.event.league} • Choose a channel to watch',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: !widget.event.isLive
                  ? const EmptyStateView(
                      icon: Icons.schedule_rounded,
                      title: 'Broadcast has not started yet',
                      subtitle:
                          'Streaming channels only appear once this match goes live.',
                    )
                  : FutureBuilder<SportEvent>(
                      future: _detailFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return ErrorStateView(
                            message: snapshot.error.toString(),
                            onRetry: () {
                              setState(() {
                                _detailFuture = ref
                                    .read(channelRepositoryProvider)
                                    .getSportEventDetail(widget.event.id);
                              });
                            },
                          );
                        }
                        final detail = snapshot.data;
                        if (detail != null && !detail.isLive) {
                          return const EmptyStateView(
                            icon: Icons.schedule_rounded,
                            title: 'Broadcast has not started yet',
                            subtitle:
                                'Streaming channels only appear once this match goes live.',
                          );
                        }
                        final channels = detail?.channels ?? const [];
                        if (channels.isEmpty) {
                          return const EmptyStateView(
                            icon: Icons.tv_off_rounded,
                            title: 'No verified live streams available',
                            subtitle:
                                'Unrelated fallback channels are hidden. Configure an external stream feed or attach matching broadcaster channels.',
                          );
                        }

                        return ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: channels.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final option = channels[index];
                            final ch = option.channel;
                            final isFav = option.canFavorite &&
                                favoriteIds.contains(ch.id);

                            return Card(
                              child: ListTile(
                                onTap: () =>
                                    widget.onSelectChannel(ch, channels),
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceElevated,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppTheme.border),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ch.logoUrl.isEmpty
                                      ? const Icon(
                                          Icons.live_tv_rounded,
                                          color: AppTheme.textSecondary,
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: ch.logoUrl,
                                          fit: BoxFit.contain,
                                          errorWidget: (_, _, _) => const Icon(
                                            Icons.live_tv_rounded,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                ),
                                title: Text(
                                  ch.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                    spacing: 6,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green
                                              .withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          option.isEventStream
                                              ? 'Match Stream'
                                              : 'Live Broadcaster',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.greenAccent,
                                          ),
                                        ),
                                      ),
                                      if (option.quality.isNotEmpty)
                                        Text(
                                          option.quality,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      if (ch.country.isNotEmpty)
                                        Text(
                                          ch.country,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (option.canFavorite)
                                      IconButton(
                                        onPressed: () => ref
                                            .read(favoritesViewModelProvider
                                                .notifier)
                                            .toggleFavorite(ch),
                                        icon: Icon(
                                          isFav
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: isFav
                                              ? AppTheme.accent
                                              : AppTheme.textSecondary,
                                        ),
                                      ),
                                    const Icon(
                                      Icons.play_circle_filled_rounded,
                                      color: AppTheme.accent,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
