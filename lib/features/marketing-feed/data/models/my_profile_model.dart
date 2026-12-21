import 'package:progress_group/features/marketing-feed/data/models/feed_author_model.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_list_model.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_post_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/my_profile_entity.dart';

/// Parser respons GET /api/marketing-feed/me/profile dan users/{id}/profile (field data).
/// `items`, `current_page`, `per_page`, `total`, `has_more` memakai format halaman feed yang sama.
/// Tab `achievements`: `items` berisi kartu fame (kind "fame") dengan bentuk seperti daftar Feeds.
class MyProfileModel {
  static MyProfileEntity fromJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['user'] as Map);
    final stats = Map<String, dynamic>.from(json['stats'] as Map);
    final tab = (json['tab'] as String?) ?? 'semua';
    final rawCounts = Map<String, dynamic>.from(
      json['counts'] as Map? ?? const {},
    );

    final isAchievements = tab == 'achievements';
    final List<FeedPostEntity> items;
    final List<FameListCardEntity> achievements;
    final int currentPage;
    final int total;
    final bool hasMore;

    if (isAchievements) {
      // Kartu fame diparse dengan parser daftar Feeds, jadi bentuknya sama dengan kartu di Feeds.
      achievements = (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => parseFameListCard(Map<String, dynamic>.from(e)))
          .toList();
      items = const [];
      currentPage = (json['current_page'] as num?)?.toInt() ?? 1;
      total = (json['total'] as num?)?.toInt() ?? achievements.length;
      hasMore = json['has_more'] == true;
    } else {
      final page = FeedPageModel.fromJson(json);
      items = page.items;
      achievements = const [];
      currentPage = page.currentPage;
      total = page.total;
      hasMore = page.hasMore;
    }

    return MyProfileEntity(
      id: (user['id'] as num).toInt(),
      name: (user['name'] as String?) ?? '',
      initials: (user['initials'] as String?) ?? '',
      photoUrl: user['photo_url'] as String?,
      winner: FeedAuthorModel.winnerFromJson(user['winner']),
      subtitle: (user['subtitle'] as String?) ?? 'Sales',
      postCount: (stats['posts'] as num?)?.toInt() ?? 0,
      likeCount: (stats['likes'] as num?)?.toInt() ?? 0,
      commentCount: (stats['comments'] as num?)?.toInt() ?? 0,
      tab: tab,
      counts: rawCounts.map((k, v) => MapEntry(k, (v as num).toInt())),
      items: items,
      achievements: achievements,
      currentPage: currentPage,
      total: total,
      hasMore: hasMore,
    );
  }
}
