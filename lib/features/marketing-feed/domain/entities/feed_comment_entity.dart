import 'package:equatable/equatable.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';

/// Komentar di post Marketing Feed. Balasan cuma satu tingkat ([replies] milik komentar utama).
class FeedCommentEntity extends Equatable {
  final int id;
  final int? parentId;
  final FeedAuthorEntity author;
  final String text;
  final DateTime createdAt;
  final int likeCount;
  final bool isLiked;
  final bool isMine;
  final List<FeedCommentEntity> replies;

  /// Disembunyikan moderator (kolom is_hidden). Hanya moderator yang melihatnya di sheet komentar.
  final bool isHidden;
  final String? hiddenByName;
  final DateTime? hiddenAt;

  const FeedCommentEntity({
    required this.id,
    this.parentId,
    required this.author,
    required this.text,
    required this.createdAt,
    this.likeCount = 0,
    this.isLiked = false,
    this.isMine = false,
    this.replies = const [],
    this.isHidden = false,
    this.hiddenByName,
    this.hiddenAt,
  });

  /// [clearHidden] = hapus data sembunyi (dipakai saat unhide), karena null di [hiddenAt] tidak bisa lewat ?? biasa.
  FeedCommentEntity copyWith({
    int? likeCount,
    bool? isLiked,
    bool? isMine,
    List<FeedCommentEntity>? replies,
    bool? isHidden,
    String? hiddenByName,
    DateTime? hiddenAt,
    bool clearHidden = false,
  }) {
    return FeedCommentEntity(
      id: id,
      parentId: parentId,
      author: author,
      text: text,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      isMine: isMine ?? this.isMine,
      replies: replies ?? this.replies,
      isHidden: isHidden ?? this.isHidden,
      hiddenByName: clearHidden ? null : (hiddenByName ?? this.hiddenByName),
      hiddenAt: clearHidden ? null : (hiddenAt ?? this.hiddenAt),
    );
  }

  @override
  List<Object?> get props => [
    id,
    parentId,
    author,
    text,
    createdAt,
    likeCount,
    isLiked,
    isMine,
    replies,
    isHidden,
    hiddenByName,
    hiddenAt,
  ];
}

/// Satu halaman komentar utama (tiap komentar sudah membawa semua balasannya).
class FeedCommentPageEntity extends Equatable {
  final List<FeedCommentEntity> items;
  final int currentPage;
  final bool hasMore;

  /// Jumlah komentar utama di server dan ukuran halaman (untuk mencari halaman terakhir saat polling).
  final int total;
  final int perPage;

  const FeedCommentPageEntity({
    required this.items,
    this.currentPage = 1,
    this.hasMore = false,
    this.total = 0,
    this.perPage = 10,
  });

  @override
  List<Object?> get props => [items, currentPage, hasMore, total, perPage];
}
