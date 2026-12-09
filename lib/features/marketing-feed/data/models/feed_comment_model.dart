import 'package:progress_group/core/utils/helpers/app_time.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_author_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';

class FeedCommentModel extends FeedCommentEntity {
  const FeedCommentModel({
    required super.id,
    super.parentId,
    required super.author,
    required super.text,
    required super.createdAt,
    super.likeCount,
    super.isLiked,
    super.isMine,
    super.replies,
    super.isHidden,
    super.hiddenByName,
    super.hiddenAt,
  });

  factory FeedCommentModel.fromJson(Map<String, dynamic> json) {
    final replies = (json['replies'] as List<dynamic>? ?? const [])
        .map((e) => FeedCommentModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final text = json['body'] as String? ?? json['text'] as String? ?? '';
    final isLiked = json['liked_by_me'] == true || json['is_liked'] == true;

    return FeedCommentModel(
      id: json['id'] as int,
      parentId: json['parent_id'] as int?,
      author: FeedAuthorModel.fromJson(
        json['author'] as Map<String, dynamic>? ?? const {},
      ),
      text: text,
      createdAt:
          DateHelper.parseServerTime(json['created_at'] as String?) ??
          AppTime.now(),
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      isLiked: isLiked,
      isMine: json['is_mine'] == true,
      replies: replies,
      // is_hidden bisa datang sebagai bool atau 0/1 dari tabel.
      isHidden: json['is_hidden'] == true || json['is_hidden'] == 1,
      hiddenByName: (json['hidden_by'] as Map<String, dynamic>?)?['name'] as String?,
      hiddenAt: DateHelper.parseServerTime(json['hidden_at'] as String?),
    );
  }

  static FeedCommentPageEntity pageFromJson(Map<String, dynamic> json) {
    return FeedCommentPageEntity(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map(
            (e) =>
                FeedCommentModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
      hasMore: json['has_more'] == true,
      total: (json['total'] as num?)?.toInt() ?? 0,
      perPage: (json['per_page'] as num?)?.toInt() ?? 10,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'parent_id': parentId,
    'author': (author as FeedAuthorModel).toJson(),
    'body': text,
    'created_at': createdAt.toIso8601String(),
    'like_count': likeCount,
    'liked_by_me': isLiked,
    'is_mine': isMine,
    'is_hidden': isHidden,
    'hidden_by': hiddenByName == null ? null : {'name': hiddenByName},
    'hidden_at': hiddenAt?.toIso8601String(),
    'replies': replies.map((e) => (e as FeedCommentModel).toJson()).toList(),
  };
}
