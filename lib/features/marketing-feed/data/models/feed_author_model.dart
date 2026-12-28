import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';

class FeedAuthorModel extends FeedAuthorEntity {
  const FeedAuthorModel({
    super.id,
    required super.name,
    super.initials,
    super.badge,
    super.subtitle,
    super.photoUrl,
    super.isOfficial,
    super.winner,
  });

  factory FeedAuthorModel.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? '-';
    final initials = json['initials'] as String? ?? '';
    final badge = json['badge'] as String? ?? json['subtitle'] as String?;
    return FeedAuthorModel(
      id: json['id'] as int? ?? 0,
      name: name,
      initials: initials,
      badge: badge,
      subtitle: badge,
      photoUrl: json['photo_url'] as String?,
      isOfficial: json['is_official'] == true || json['is_moderator'] == true,
      winner: winnerFromJson(json['winner']),
    );
  }

  /// Parser `winner` (dipakai author di feed dan `user` di respons profil).
  static FeedAuthorWinner? winnerFromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    DateTime? parse(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final media = raw['media'];
    return FeedAuthorWinner(
      userId: (raw['user_id'] as num?)?.toInt() ?? 0,
      active: raw['active'] == true || raw['active'] == 1,
      category: (raw['category'] ?? '').toString(),
      mediaUrl: media is Map ? media['url'] as String? : null,
      mediaThumbUrl: media is Map ? media['thumb_url'] as String? : null,
      rank: (raw['rank'] ?? '').toString(),
      program: (raw['program'] ?? '').toString(),
      periodStart: parse(raw['period_start']),
      periodEnd: parse(raw['period_end']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'initials': initials,
    'badge': badge,
    'photo_url': photoUrl,
    'is_official': isOfficial,
  };
}
