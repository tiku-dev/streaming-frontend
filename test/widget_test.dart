import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/data/repositories/channel_repository.dart';
import 'package:frontend/data/services/channel_api_service.dart';
import 'package:frontend/domain/models/category.dart';
import 'package:frontend/domain/models/channel.dart';
import 'package:frontend/domain/models/paginated_channels.dart';
import 'package:frontend/domain/models/sport_event.dart';
import 'package:frontend/main.dart';
import 'package:frontend/providers/core_providers.dart';
import 'package:frontend/ui/features/home/view_models/home_view_model.dart';
import 'package:frontend/ui/features/player/view_models/player_view_model.dart';
import 'package:frontend/ui/features/search/views/search_view.dart';
import 'package:frontend/ui/features/sports/views/sports_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeChannelRepository extends ChannelRepository {
  FakeChannelRepository()
      : super(apiService: ChannelApiService(dio: Dio()));

  final List<ChannelCategory> categories = const [
    ChannelCategory(id: 1, name: 'News', slug: 'news', onlineChannelCount: 1),
    ChannelCategory(
      id: 2,
      name: 'Sports',
      slug: 'sports',
      onlineChannelCount: 1,
    ),
  ];

  final List<Channel> allChannels = [
    const Channel(
      id: 1,
      name: 'Global News Live',
      streamUrl: 'https://example.com/news.m3u8',
      category: ChannelCategory(id: 1, name: 'News', slug: 'news'),
      country: 'US',
      language: 'English',
    ),
    const Channel(
      id: 2,
      name: 'Premier Sports HD',
      streamUrl: 'https://example.com/sports.m3u8',
      category: ChannelCategory(id: 2, name: 'Sports', slug: 'sports'),
      country: 'GB',
      language: 'English',
    ),
  ];

  @override
  Future<Map<String, dynamic>> checkHealth() async => {
        'status': 'ok',
        'online_channels': allChannels.length,
      };

  @override
  Future<List<ChannelCategory>> getCategories() async => categories;

  @override
  Future<List<String>> getCountries() async => ['GB', 'US'];

  @override
  Future<PaginatedChannels> getChannels({
    int page = 1,
    int pageSize = 30,
    String? categorySlug,
    String? country,
    String? search,
    List<int>? ids,
  }) async {
    Iterable<Channel> filtered = allChannels;
    if (categorySlug != null && categorySlug.isNotEmpty) {
      filtered = filtered.where((c) => c.category?.slug == categorySlug);
    }
    if (country != null && country.isNotEmpty) {
      filtered = filtered.where((c) => c.country == country);
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      filtered = filtered.where((c) => c.name.toLowerCase().contains(q));
    }
    if (ids != null && ids.isNotEmpty) {
      filtered = filtered.where((c) => ids.contains(c.id));
    }
    final list = filtered.toList();
    return PaginatedChannels(count: list.length, results: list);
  }

  @override
  Future<ReportStreamResult> reportBrokenStream({
    required int channelId,
    String reason = 'offline',
    String details = '',
  }) async {
    return ReportStreamResult(
      id: channelId,
      isOnline: false,
      reportCount: 1,
      message: 'Channel flagged offline for verification.',
    );
  }

  late final List<SportEvent> sportsEvents = [
    SportEvent(
      id: 101,
      title: 'Real Madrid vs Barcelona',
      sport: 'Soccer',
      league: 'LaLiga',
      homeTeam: 'Real Madrid',
      awayTeam: 'Barcelona',
      homeScore: '2',
      awayScore: '1',
      status: 'live',
      statusDetail: "72'",
      broadcastNames: const ['ESPN Deportes', 'Premier Sports'],
      channelCount: 2,
      matchedChannelCount: 2,
      channels: [
        const EventChannelOption(
          channel: Channel(
            id: 3,
            name: 'ESPN Deportes HD',
            streamUrl: 'https://example.com/espn-deportes.m3u8',
            category: ChannelCategory(id: 2, name: 'Sports', slug: 'sports'),
            country: 'US',
            language: 'Spanish',
          ),
          matchSource: 'linked',
          canFavorite: true,
          canReport: true,
        ),
        const EventChannelOption(
          channel: Channel(
            id: -501,
            name: 'El Clasico Match Stream 1080p',
            streamUrl: 'https://example.com/clasico-live.m3u8',
            language: 'Spanish',
          ),
          matchSource: 'event_stream',
          quality: '1080p',
          canFavorite: false,
          canReport: false,
        ),
      ],
    ),
    SportEvent(
      id: 102,
      title: 'Los Angeles Lakers vs Boston Celtics',
      sport: 'Basketball',
      league: 'NBA',
      homeTeam: 'Los Angeles Lakers',
      awayTeam: 'Boston Celtics',
      status: 'upcoming',
      statusDetail: '8:00 PM',
      broadcastNames: const ['TNT'],
      channelCount: 0,
      matchedChannelCount: 0,
      channels: const [],
    ),
  ];

  @override
  Future<SportsFiltersInfo> getSportsFiltersInfo({int windowHours = 24}) async =>
      SportsFiltersInfo(
        sports: const ['Basketball', 'Soccer'],
        leagues: const ['LaLiga', 'NBA'],
        windowHours: windowHours,
      );

  @override
  Future<List<String>> getSportsFilters() async => ['Basketball', 'Soccer'];

  int syncCalls = 0;

  @override
  Future<SportsSyncResult> syncSportsEvents({int windowHours = 24}) async {
    syncCalls++;
    return const SportsSyncResult(
      synced: true,
      liveCount: 1,
      upcomingCount: 1,
    );
  }

  @override
  Future<PaginatedSportEvents> getSportEvents({
    int page = 1,
    int pageSize = 30,
    String? sport,
    String? league,
    String? status,
    String? search,
    int windowHours = 24,
  }) async {
    Iterable<SportEvent> filtered = sportsEvents;
    if (sport != null && sport.isNotEmpty) {
      filtered = filtered.where((e) => e.sport == sport);
    }
    if (league != null && league.isNotEmpty) {
      filtered = filtered.where((e) => e.league == league);
    }
    if (status != null && status.isNotEmpty) {
      filtered = filtered.where((e) => e.status == status);
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      filtered = filtered.where(
        (e) =>
            e.title.toLowerCase().contains(q) ||
            e.homeTeam.toLowerCase().contains(q) ||
            e.awayTeam.toLowerCase().contains(q) ||
            e.league.toLowerCase().contains(q),
      );
    }
    final list = filtered.toList();
    return PaginatedSportEvents(count: list.length, results: list);
  }

  @override
  Future<SportEvent> getSportEventDetail(int eventId) async {
    return sportsEvents.firstWhere((e) => e.id == eventId);
  }
}

void main() {
  testWidgets('Browse, filter categories, favorite toggle, and search', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeRepo = FakeChannelRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          channelRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const LiveTvApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Global News Live'), findsOneWidget);
    expect(find.text('Premier Sports HD'), findsOneWidget);
    expect(find.text('News (1)'), findsOneWidget);
    expect(find.text('Sports (1)'), findsOneWidget);

    // Filter by Sports category chip
    await tester.tap(find.text('Sports (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Global News Live'), findsNothing);
    expect(find.text('Premier Sports HD'), findsOneWidget);

    // Pin favorite channel
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pumpAndSettle();

    // Switch to Favorites tab
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Premier Sports HD'), findsOneWidget);

    // Unpin favorite channel
    await tester.tap(find.byIcon(Icons.favorite_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('No favorite channels yet'), findsOneWidget);

    // Switch to Search tab and test debounced search
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Search'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(SearchView),
        matching: find.byType(TextField),
      ),
      'Global',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Global News Live'), findsOneWidget);
    expect(find.text('Premier Sports HD'), findsNothing);
  });

  testWidgets('Sports tab lists live matches and opens multi-channel picker', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeRepo = FakeChannelRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          channelRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const LiveTvApp(),
      ),
    );

    await tester.pumpAndSettle();

    // Navigate to Sports tab
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Sports'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Live Sports'), findsOneWidget);
    expect(find.text('Next 24h'), findsOneWidget);
    expect(find.text('Real Madrid'), findsOneWidget);
    expect(find.text('Barcelona'), findsOneWidget);
    expect(find.text('Los Angeles Lakers'), findsOneWidget);
    expect(find.text('No stream yet'), findsOneWidget);
    expect(find.text('2 live streams'), findsOneWidget);

    // Filter by NBA and tap upcoming match: shows no channels before broadcast
    await tester.tap(find.widgetWithText(ChoiceChip, 'NBA'));
    await tester.pumpAndSettle();
    expect(find.text('Los Angeles Lakers'), findsOneWidget);
    expect(find.text('Real Madrid'), findsNothing);

    await tester.tap(find.text('Los Angeles Lakers'));
    await tester.pumpAndSettle();
    expect(find.text('Broadcast has not started yet'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'All Leagues'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Refresh sports events'));
    await tester.pumpAndSettle();
    expect(fakeRepo.syncCalls, 1);

    // Search for Real Madrid
    await tester.enterText(
      find.descendant(
        of: find.byType(SportsView),
        matching: find.byType(TextField),
      ),
      'Real Madrid',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Barcelona'), findsOneWidget);
    expect(find.text('Los Angeles Lakers'), findsNothing);

    // Tap the live match to view verified match streams
    await tester.tap(find.text('Barcelona'));
    await tester.pumpAndSettle();

    expect(find.text('Real Madrid vs Barcelona'), findsOneWidget);
    expect(find.text('LaLiga • Choose a channel to watch'), findsOneWidget);
    expect(find.text('ESPN Deportes HD'), findsOneWidget);
    expect(find.text('El Clasico Match Stream 1080p'), findsOneWidget);
    expect(find.text('Live Broadcaster'), findsOneWidget);
    expect(find.text('Match Stream'), findsOneWidget);
  });

  test('PlayerReportViewModel removes reported offline channel from Home', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeRepo = FakeChannelRepository();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        channelRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    container.listen(homeViewModelProvider, (_, _) {});
    container.listen(playerReportViewModelProvider, (_, _) {});

    await container.read(homeViewModelProvider.notifier).loadInitial();
    expect(container.read(homeViewModelProvider).channels, hasLength(2));

    final result = await container
        .read(playerReportViewModelProvider.notifier)
        .submitReport(channelId: 1, reason: 'offline');

    expect(result.isOnline, isFalse);
    expect(
      container.read(homeViewModelProvider).channels.map((c) => c.id),
      [2],
    );
    expect(container.read(playerReportViewModelProvider).hasReported(1), isTrue);
  });
}
