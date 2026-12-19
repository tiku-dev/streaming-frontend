import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/data/repositories/channel_repository.dart';
import 'package:frontend/data/services/channel_api_service.dart';
import 'package:frontend/domain/models/category.dart';
import 'package:frontend/domain/models/channel.dart';
import 'package:frontend/domain/models/paginated_channels.dart';
import 'package:frontend/main.dart';
import 'package:frontend/providers/core_providers.dart';
import 'package:frontend/ui/features/home/view_models/home_view_model.dart';
import 'package:frontend/ui/features/player/view_models/player_view_model.dart';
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
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Global');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Global News Live'), findsOneWidget);
    expect(find.text('Premier Sports HD'), findsNothing);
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
