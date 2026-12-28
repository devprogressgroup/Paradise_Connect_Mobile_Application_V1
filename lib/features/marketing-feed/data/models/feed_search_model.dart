import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';

/// Parsing respons tab "Orang" dari `GET /marketing-feed/search?tab=people`.
class FeedSearchPersonModel extends FeedSearchPersonEntity {
  const FeedSearchPersonModel({
    required super.id,
    required super.name,
    super.initials,
    super.photoUrl,
    super.postCount,
  });

  factory FeedSearchPersonModel.fromJson(Map<String, dynamic> json) {
    return FeedSearchPersonModel(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '') as String,
      initials: (json['initials'] ?? '') as String,
      photoUrl: json['photo_url'] as String?,
      postCount: (json['post_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class FeedSearchPeoplePageModel extends FeedSearchPeoplePageEntity {
  const FeedSearchPeoplePageModel({
    super.items,
    super.currentPage,
    super.perPage,
    super.total,
    super.hasMore,
  });

  factory FeedSearchPeoplePageModel.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const [])
        .map((e) => FeedSearchPersonModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final currentPage = (json['current_page'] as num?)?.toInt() ?? 1;
    final perPage = (json['per_page'] as num?)?.toInt() ?? 20;
    return FeedSearchPeoplePageModel(
      items: items,
      currentPage: currentPage,
      perPage: perPage,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      hasMore: json['has_more'] as bool? ?? false,
    );
  }
}
