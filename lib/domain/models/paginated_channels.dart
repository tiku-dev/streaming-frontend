import 'channel.dart';

/// Paginated response wrapper matching DRF PageNumberPagination payloads.
class PaginatedChannels {
  const PaginatedChannels({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final String? next;
  final String? previous;
  final List<Channel> results;

  bool get hasMore => next != null && next!.isNotEmpty;

  factory PaginatedChannels.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    final items = <Channel>[];
    if (rawResults is List) {
      for (final item in rawResults) {
        if (item is Map<String, dynamic>) {
          items.add(Channel.fromJson(item));
        }
      }
    }

    return PaginatedChannels(
      count: (json['count'] as num?)?.toInt() ?? items.length,
      next: json['next'] as String?,
      previous: json['previous'] as String?,
      results: items,
    );
  }
}

/// Outcome returned by POST /api/channels/{id}/report/.
class ReportStreamResult {
  const ReportStreamResult({
    required this.id,
    required this.isOnline,
    required this.reportCount,
    required this.message,
  });

  final int id;
  final bool isOnline;
  final int reportCount;
  final String message;

  factory ReportStreamResult.fromJson(Map<String, dynamic> json) {
    return ReportStreamResult(
      id: (json['id'] as num?)?.toInt() ?? 0,
      isOnline: (json['is_online'] as bool?) ?? false,
      reportCount: (json['report_count'] as num?)?.toInt() ?? 0,
      message:
          (json['message'] as String?) ?? 'Stream reported for review.',
    );
  }
}
