import 'category.dart';

/// Domain model representing a live TV channel.
class Channel {
  const Channel({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.tvgId = '',
    this.logoUrl = '',
    this.category,
    this.country = '',
    this.language = '',
    this.httpHeaders = const {},
    this.isOnline = true,
    this.lastChecked,
    this.reportCount = 0,
  });

  final int id;
  final String name;
  final String streamUrl;
  final String tvgId;
  final String logoUrl;
  final ChannelCategory? category;
  final String country;
  final String language;
  final Map<String, String> httpHeaders;
  final bool isOnline;
  final DateTime? lastChecked;
  final int reportCount;

  factory Channel.fromJson(Map<String, dynamic> json) {
    final rawHeaders = json['http_headers'];
    final parsedHeaders = <String, String>{};
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        if (entry.key != null && entry.value != null) {
          parsedHeaders[entry.key.toString()] = entry.value.toString();
        }
      }
    }

    final rawCategory = json['category'];
    final rawLastChecked = json['last_checked'];

    return Channel(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? 'Unnamed Channel',
      streamUrl: (json['stream_url'] as String?) ?? '',
      tvgId: (json['tvg_id'] as String?) ?? '',
      logoUrl: (json['logo_url'] as String?) ?? '',
      category: rawCategory is Map<String, dynamic>
          ? ChannelCategory.fromJson(rawCategory)
          : null,
      country: (json['country'] as String?) ?? '',
      language: (json['language'] as String?) ?? '',
      httpHeaders: parsedHeaders,
      isOnline: (json['is_online'] as bool?) ?? true,
      lastChecked: rawLastChecked is String && rawLastChecked.isNotEmpty
          ? DateTime.tryParse(rawLastChecked)
          : null,
      reportCount: (json['report_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'tvg_id': tvgId,
      'stream_url': streamUrl,
      'logo_url': logoUrl,
      'category': category?.toJson(),
      'country': country,
      'language': language,
      'http_headers': httpHeaders,
      'is_online': isOnline,
      'last_checked': lastChecked?.toIso8601String(),
      'report_count': reportCount,
    };
  }

  Channel copyWith({
    bool? isOnline,
    int? reportCount,
  }) {
    return Channel(
      id: id,
      name: name,
      streamUrl: streamUrl,
      tvgId: tvgId,
      logoUrl: logoUrl,
      category: category,
      country: country,
      language: language,
      httpHeaders: httpHeaders,
      isOnline: isOnline ?? this.isOnline,
      lastChecked: lastChecked,
      reportCount: reportCount ?? this.reportCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Channel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
