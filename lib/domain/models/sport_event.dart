import 'channel.dart';

/// Stream/channel option tied strictly to a broadcasting live sports match.
class EventChannelOption {
  const EventChannelOption({
    required this.channel,
    this.matchSource = 'linked',
    this.quality = '',
    this.canFavorite = true,
    this.canReport = true,
  });

  final Channel channel;
  final String matchSource;
  final String quality;
  final bool canFavorite;
  final bool canReport;

  bool get isEventStream => matchSource == 'event_stream';
  bool get isMatchedBroadcast =>
      matchSource == 'linked' || matchSource == 'event_stream';

  factory EventChannelOption.fromJson(Map<String, dynamic> json) {
    return EventChannelOption(
      channel: Channel.fromJson(json),
      matchSource: (json['match_source'] as String?) ?? 'linked',
      quality: (json['quality'] as String?) ?? '',
      canFavorite: (json['can_favorite'] as bool?) ?? true,
      canReport: (json['can_report'] as bool?) ?? true,
    );
  }
}

/// Live or upcoming sports fixture with selectable broadcast channels.
class SportEvent {
  const SportEvent({
    required this.id,
    required this.title,
    required this.sport,
    required this.league,
    this.homeTeam = '',
    this.awayTeam = '',
    this.homeLogo = '',
    this.awayLogo = '',
    this.homeScore = '',
    this.awayScore = '',
    this.status = 'upcoming',
    this.statusDetail = '',
    this.startTime,
    this.broadcastNames = const [],
    this.channelCount = 0,
    this.matchedChannelCount = 0,
    this.channels = const [],
  });

  final int id;
  final String title;
  final String sport;
  final String league;
  final String homeTeam;
  final String awayTeam;
  final String homeLogo;
  final String awayLogo;
  final String homeScore;
  final String awayScore;
  final String status;
  final String statusDetail;
  final DateTime? startTime;
  final List<String> broadcastNames;
  final int channelCount;
  final int matchedChannelCount;
  final List<EventChannelOption> channels;

  bool get isLive => status == 'live';

  factory SportEvent.fromJson(Map<String, dynamic> json) {
    final rawBroadcasts = json['broadcast_names'];
    final broadcasts = <String>[];
    if (rawBroadcasts is List) {
      for (final item in rawBroadcasts) {
        final str = item?.toString().trim() ?? '';
        if (str.isNotEmpty) broadcasts.add(str);
      }
    }

    final rawChannels = json['channels'];
    final parsedChannels = <EventChannelOption>[];
    if (rawChannels is List) {
      for (final item in rawChannels) {
        if (item is Map<String, dynamic>) {
          parsedChannels.add(EventChannelOption.fromJson(item));
        }
      }
    }

    final rawStart = json['start_time'];

    return SportEvent(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? 'Sports Event',
      sport: (json['sport'] as String?) ?? '',
      league: (json['league'] as String?) ?? '',
      homeTeam: (json['home_team'] as String?) ?? '',
      awayTeam: (json['away_team'] as String?) ?? '',
      homeLogo: (json['home_logo'] as String?) ?? '',
      awayLogo: (json['away_logo'] as String?) ?? '',
      homeScore: (json['home_score'] as String?) ?? '',
      awayScore: (json['away_score'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'upcoming',
      statusDetail: (json['status_detail'] as String?) ?? '',
      startTime: rawStart is String && rawStart.isNotEmpty
          ? DateTime.tryParse(rawStart)
          : null,
      broadcastNames: broadcasts,
      channelCount: (json['channel_count'] as num?)?.toInt() ?? parsedChannels.length,
      matchedChannelCount: (json['matched_channel_count'] as num?)?.toInt() ?? 0,
      channels: parsedChannels,
    );
  }
}

/// Paginated wrapper for GET /api/sports/.
class PaginatedSportEvents {
  const PaginatedSportEvents({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final String? next;
  final String? previous;
  final List<SportEvent> results;

  bool get hasMore => next != null && next!.isNotEmpty;

  factory PaginatedSportEvents.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    final items = <SportEvent>[];
    if (rawResults is List) {
      for (final item in rawResults) {
        if (item is Map<String, dynamic>) {
          items.add(SportEvent.fromJson(item));
        }
      }
    }

    return PaginatedSportEvents(
      count: (json['count'] as num?)?.toInt() ?? items.length,
      next: json['next'] as String?,
      previous: json['previous'] as String?,
      results: items,
    );
  }
}

/// Metadata and available sport/league facets returned by GET /api/sports/filters/.
class SportsFiltersInfo {
  const SportsFiltersInfo({
    this.sports = const [],
    this.leagues = const [],
    this.windowHours = 24,
    this.lastSyncedAt = '',
    this.warning = '',
    this.onlineSportsChannels = 0,
  });

  final List<String> sports;
  final List<String> leagues;
  final int windowHours;
  final String lastSyncedAt;
  final String warning;
  final int onlineSportsChannels;

  factory SportsFiltersInfo.fromJson(Map<String, dynamic> json) {
    List<String> parseStrings(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return SportsFiltersInfo(
      sports: parseStrings(json['sports']),
      leagues: parseStrings(json['leagues']),
      windowHours: (json['window_hours'] as num?)?.toInt() ?? 24,
      lastSyncedAt: (json['last_synced_at'] as String?) ?? '',
      warning: (json['warning'] as String?) ?? '',
      onlineSportsChannels:
          (json['online_sports_channels'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Result returned by POST /api/sports/sync/.
class SportsSyncResult {
  const SportsSyncResult({
    required this.synced,
    this.liveCount = 0,
    this.upcomingCount = 0,
    this.lastSyncedAt = '',
    this.warning = '',
  });

  final bool synced;
  final int liveCount;
  final int upcomingCount;
  final String lastSyncedAt;
  final String warning;

  factory SportsSyncResult.fromJson(Map<String, dynamic> json) {
    return SportsSyncResult(
      synced: (json['synced'] as bool?) ?? false,
      liveCount: (json['live_count'] as num?)?.toInt() ?? 0,
      upcomingCount: (json['upcoming_count'] as num?)?.toInt() ?? 0,
      lastSyncedAt: (json['last_synced_at'] as String?) ?? '',
      warning: (json['warning'] as String?) ?? '',
    );
  }
}
