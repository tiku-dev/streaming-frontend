import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../domain/models/category.dart';
import '../../domain/models/channel.dart';
import '../../domain/models/paginated_channels.dart';
import '../../domain/models/sport_event.dart';

/// Stateless HTTP service communicating with the Django REST Framework backend.
class ChannelApiService {
  const ChannelApiService({required this._dio});

  final Dio _dio;

  Future<Map<String, dynamic>> checkHealth() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/health/');
      return response.data ?? const {'status': 'ok'};
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<ChannelCategory>> fetchCategories() async {
    try {
      final response = await _dio.get<List<dynamic>>('/categories/');
      final items = response.data ?? const [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(ChannelCategory.fromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<String>> fetchCountries() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/countries/');
      final raw = response.data?['countries'];
      if (raw is List) {
        return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      }
      return const [];
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<PaginatedChannels> fetchChannels({
    int page = 1,
    int pageSize = AppConfig.defaultPageSize,
    String? categorySlug,
    String? country,
    String? search,
    List<int>? ids,
  }) async {
    final queryParams = <String, dynamic>{'page': page, 'page_size': pageSize};
    if (categorySlug != null && categorySlug.isNotEmpty) {
      queryParams['category'] = categorySlug;
    }
    if (country != null && country.isNotEmpty) {
      queryParams['country'] = country;
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (ids != null && ids.isNotEmpty) {
      queryParams['ids'] = ids.join(',');
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/channels/',
        queryParameters: queryParams,
      );
      return PaginatedChannels.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Channel> fetchChannelById(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/channels/$id/');
      return Channel.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<ReportStreamResult> reportChannel({
    required int channelId,
    String reason = 'offline',
    String details = '',
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/channels/$channelId/report/',
        data: {'reason': reason, 'details': details},
      );
      return ReportStreamResult.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SportsFiltersInfo> fetchSportsFiltersInfo({
    int windowHours = 24,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/sports/filters/',
        queryParameters: {'window_hours': windowHours},
      );
      return SportsFiltersInfo.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<String>> fetchSportsFilters() async {
    final info = await fetchSportsFiltersInfo();
    return info.sports;
  }

  Future<PaginatedSportEvents> fetchSportEvents({
    int page = 1,
    int pageSize = AppConfig.defaultPageSize,
    String? sport,
    String? league,
    String? status,
    String? search,
    int windowHours = 24,
  }) async {
    final queryParams = <String, dynamic>{
      'page': page,
      'page_size': pageSize,
      'window_hours': windowHours,
    };
    if (sport != null && sport.isNotEmpty) {
      queryParams['sport'] = sport;
    }
    if (league != null && league.isNotEmpty) {
      queryParams['league'] = league;
    }
    if (status != null && status.isNotEmpty) {
      queryParams['status'] = status;
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/sports/',
        queryParameters: queryParams,
      );
      return PaginatedSportEvents.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SportsSyncResult> syncSportsEvents({int windowHours = 24}) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/sports/sync/',
        queryParameters: {'window_hours': windowHours},
      );
      return SportsSyncResult.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SportEvent> fetchSportEventDetail(int eventId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/sports/$eventId/',
      );
      return SportEvent.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
