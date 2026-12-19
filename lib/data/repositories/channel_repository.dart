import '../../core/config/app_config.dart';
import '../../domain/models/category.dart';
import '../../domain/models/channel.dart';
import '../../domain/models/paginated_channels.dart';
import '../../domain/models/sport_event.dart';
import '../services/channel_api_service.dart';

/// Repository exposing live channel data and broken-stream reporting.
class ChannelRepository {
  const ChannelRepository({required this._apiService});

  final ChannelApiService _apiService;

  Future<Map<String, dynamic>> checkHealth() => _apiService.checkHealth();

  Future<List<ChannelCategory>> getCategories() =>
      _apiService.fetchCategories();

  Future<List<String>> getCountries() => _apiService.fetchCountries();

  Future<PaginatedChannels> getChannels({
    int page = 1,
    int pageSize = AppConfig.defaultPageSize,
    String? categorySlug,
    String? country,
    String? search,
    List<int>? ids,
  }) {
    return _apiService.fetchChannels(
      page: page,
      pageSize: pageSize,
      categorySlug: categorySlug,
      country: country,
      search: search,
      ids: ids,
    );
  }

  Future<Channel> getChannel(int id) => _apiService.fetchChannelById(id);

  Future<ReportStreamResult> reportBrokenStream({
    required int channelId,
    String reason = 'offline',
    String details = '',
  }) {
    return _apiService.reportChannel(
      channelId: channelId,
      reason: reason,
      details: details,
    );
  }

  Future<SportsFiltersInfo> getSportsFiltersInfo({int windowHours = 24}) =>
      _apiService.fetchSportsFiltersInfo(windowHours: windowHours);

  Future<List<String>> getSportsFilters() => _apiService.fetchSportsFilters();

  Future<PaginatedSportEvents> getSportEvents({
    int page = 1,
    int pageSize = AppConfig.defaultPageSize,
    String? sport,
    String? league,
    String? status,
    String? search,
    int windowHours = 24,
  }) {
    return _apiService.fetchSportEvents(
      page: page,
      pageSize: pageSize,
      sport: sport,
      league: league,
      status: status,
      search: search,
      windowHours: windowHours,
    );
  }

  Future<SportsSyncResult> syncSportsEvents({int windowHours = 24}) =>
      _apiService.syncSportsEvents(windowHours: windowHours);

  Future<SportEvent> getSportEventDetail(int eventId) =>
      _apiService.fetchSportEventDetail(eventId);
}
