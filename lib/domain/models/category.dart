/// Domain model representing a live TV channel category.
class ChannelCategory {
  const ChannelCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.onlineChannelCount = 0,
  });

  final int id;
  final String name;
  final String slug;
  final int onlineChannelCount;

  factory ChannelCategory.fromJson(Map<String, dynamic> json) {
    return ChannelCategory(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? 'General',
      slug: (json['slug'] as String?) ?? 'general',
      onlineChannelCount:
          (json['online_channel_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'online_channel_count': onlineChannelCount,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChannelCategory &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          slug == other.slug;

  @override
  int get hashCode => Object.hash(id, slug);
}
