import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/config/app_config.dart';
import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/data/repositories/favorites_repository.dart';
import 'package:frontend/data/services/local_storage_service.dart';
import 'package:frontend/domain/models/category.dart';
import 'package:frontend/domain/models/channel.dart';
import 'package:frontend/domain/models/paginated_channels.dart';
import 'package:frontend/domain/models/sport_event.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Domain models JSON parsing', () {
    test('parses Channel, Category, and PaginatedChannels', () {
      final json = {
        'count': 2,
        'next': 'http://10.0.2.2:8000/api/channels/?page=2',
        'previous': null,
        'results': [
          {
            'id': 10,
            'name': 'World News HD',
            'tvg_id': 'WorldNews.us',
            'stream_url': 'https://example.com/news.m3u8',
            'logo_url': 'https://example.com/logo.png',
            'category': {
              'id': 1,
              'name': 'News',
              'slug': 'news',
            },
            'country': 'US',
            'language': 'English',
            'http_headers': {'User-Agent': 'LiveTV'},
            'is_online': true,
            'last_checked': '2026-12-18T20:00:00Z',
            'report_count': 0,
          },
        ],
      };

      final paginated = PaginatedChannels.fromJson(json);
      expect(paginated.count, 2);
      expect(paginated.hasMore, isTrue);
      expect(paginated.results, hasLength(1));

      final channel = paginated.results.first;
      expect(channel.id, 10);
      expect(channel.name, 'World News HD');
      expect(channel.category?.slug, 'news');
      expect(channel.httpHeaders['User-Agent'], 'LiveTV');
      expect(channel.copyWith(isOnline: false).isOnline, isFalse);

      final roundTrip = Channel.fromJson(channel.toJson());
      expect(roundTrip, equals(channel));
      expect(
        ChannelCategory.fromJson({'id': 1, 'name': 'News', 'slug': 'news', 'online_channel_count': 4})
            .onlineChannelCount,
        4,
      );
    });

    test('normalizes API base URLs consistently', () {
      expect(
        ApiClient.normalizeBaseUrl(''),
        AppConfig.defaultApiBaseUrl,
      );
      expect(
        ApiClient.normalizeBaseUrl('http://192.168.1.10:8000/'),
        'http://192.168.1.10:8000/api',
      );
      expect(
        ApiClient.normalizeBaseUrl('https://tv.example.com/api/'),
        'https://tv.example.com/api',
      );
    });

    test('parses SportEvent, EventChannelOption, and PaginatedSportEvents', () {
      final json = {
        'count': 1,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 42,
            'title': 'Real Madrid vs Barcelona',
            'sport': 'Soccer',
            'league': 'LaLiga',
            'home_team': 'Real Madrid',
            'away_team': 'Barcelona',
            'home_logo': 'https://example.com/rm.png',
            'away_logo': 'https://example.com/fcb.png',
            'home_score': '2',
            'away_score': '1',
            'status': 'live',
            'status_detail': "72'",
            'start_time': '2026-12-19T20:00:00Z',
            'broadcast_names': ['ESPN Deportes', 'Premier Sports'],
            'channel_count': 2,
            'matched_channel_count': 1,
            'channels': [
              {
                'id': 3,
                'name': 'ESPN Deportes HD',
                'tvg_id': 'ESPNDeportes.us',
                'stream_url': 'https://example.com/espn.m3u8',
                'logo_url': '',
                'category': {'id': 2, 'name': 'Sports', 'slug': 'sports'},
                'country': 'US',
                'language': 'Spanish',
                'http_headers': <String, String>{},
                'is_online': true,
                'last_checked': null,
                'report_count': 0,
                'match_source': 'linked',
                'can_favorite': true,
                'can_report': true,
              },
              {
                'id': -501,
                'name': 'La Liga Match Stream 1080p',
                'tvg_id': '',
                'stream_url': 'https://example.com/match-stream.m3u8',
                'logo_url': '',
                'category': {'id': 0, 'name': 'LaLiga', 'slug': 'live-match'},
                'country': '',
                'language': 'Spanish',
                'quality': '1080p',
                'http_headers': <String, String>{},
                'is_online': true,
                'last_checked': null,
                'report_count': 0,
                'match_source': 'event_stream',
                'can_favorite': false,
                'can_report': false,
              },
            ],
          },
        ],
      };

      final paginated = PaginatedSportEvents.fromJson(json);
      expect(paginated.count, 1);
      expect(paginated.hasMore, isFalse);
      expect(paginated.results, hasLength(1));

      final event = paginated.results.first;
      expect(event.id, 42);
      expect(event.title, 'Real Madrid vs Barcelona');
      expect(event.isLive, isTrue);
      expect(event.broadcastNames, ['ESPN Deportes', 'Premier Sports']);
      expect(event.channelCount, 2);
      expect(event.matchedChannelCount, 1);
      expect(event.channels, hasLength(2));
      expect(event.channels.first.channel.name, 'ESPN Deportes HD');
      expect(event.channels.first.isMatchedBroadcast, isTrue);
      expect(event.channels.first.canFavorite, isTrue);
      expect(event.channels.last.isEventStream, isTrue);
      expect(event.channels.last.canFavorite, isFalse);
      expect(event.channels.last.canReport, isFalse);
      expect(event.channels.last.quality, '1080p');

      final filters = SportsFiltersInfo.fromJson({
        'sports': ['Basketball', 'Soccer'],
        'leagues': ['LaLiga', 'NBA'],
        'window_hours': 24,
        'last_synced_at': '2026-12-19T05:00:00Z',
        'warning': '',
        'online_sports_channels': 12,
      });
      expect(filters.leagues, ['LaLiga', 'NBA']);
      expect(filters.windowHours, 24);
      expect(filters.onlineSportsChannels, 12);

      final syncRes = SportsSyncResult.fromJson({
        'synced': true,
        'live_count': 3,
        'upcoming_count': 8,
        'last_synced_at': '2026-12-19T05:05:00Z',
        'warning': '',
      });
      expect(syncRes.synced, isTrue);
      expect(syncRes.liveCount, 3);
      expect(syncRes.upcomingCount, 8);
    });
  });

  group('LocalStorageService and FavoritesRepository', () {
    test('persists and toggles favorite channels and custom server URL', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(preferences: prefs);
      final repo = FavoritesRepository(storage: storage);

      const channel = Channel(
        id: 7,
        name: 'Sports 24/7',
        streamUrl: 'https://example.com/sports.m3u8',
        country: 'GB',
      );

      expect(repo.getFavorites(), isEmpty);

      final afterAdd = await repo.toggleFavorite(channel);
      expect(afterAdd, [channel]);
      expect(repo.getFavorites(), [channel]);

      final afterRemove = await repo.toggleFavorite(channel);
      expect(afterRemove, isEmpty);

      await storage.setCustomServerUrl('http://192.168.1.42:8000/api');
      expect(storage.getCustomServerUrl(), 'http://192.168.1.42:8000/api');
      await storage.setCustomServerUrl(null);
      expect(storage.getCustomServerUrl(), isNull);
    });
  });
}
