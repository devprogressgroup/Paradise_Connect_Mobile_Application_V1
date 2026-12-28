import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'home_ref_entity.dart';
import 'feed_list_entity.dart';
import 'feed_report_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';

enum FeedPostType { post, poll, link }

/// `published` tayang di feed, `scheduled` tayang otomatis di [FeedPostEntity.publishAt],
/// `draft` disimpan moderator, `review`/`rejected` kiriman sales yang menunggu/ditolak moderator.
enum FeedPostStatus { published, scheduled, draft, review, rejected }

enum FeedReaction { none, like, dislike }

class FeedTownshipEntity extends Equatable {
  final int id;
  final String code;

  const FeedTownshipEntity({required this.id, required this.code});

  @override
  List<Object?> get props => [id, code];
}

class FeedMediaEntity extends Equatable {
  final int? id;
  final String? url;
  final String? label;
  final bool isVideo;
  final int? width;
  final int? height;

  /// Thumbnail kecil dari backend (`thumb_url`) untuk kartu dan grid. Layar penuh tetap memakai [url].
  final String? thumbUrl;

  /// Isi file yang baru dipilih dari galeri (belum ter-upload) — dipakai untuk preview lokal.
  final Uint8List? bytes;
  final String? fileName;
  final String? filePath;

  const FeedMediaEntity({
    this.id,
    this.url,
    this.label,
    this.isVideo = false,
    this.width,
    this.height,
    this.thumbUrl,
    this.bytes,
    this.fileName,
    this.filePath,
  });

  @override
  List<Object?> get props => [
    id,
    url,
    label,
    isVideo,
    width,
    height,
    thumbUrl,
    bytes,
    fileName,
    filePath,
  ];
}

/// Pengaturan interaksi per post yang diatur moderator. [allowReply] tidak berlaku kalau
/// [allowComment] mati.
class FeedInteractionSettings extends Equatable {
  final bool allowLike;
  final bool allowDislike;
  final bool allowComment;
  final bool allowReply;
  final bool allowShare;

  const FeedInteractionSettings({
    this.allowLike = true,
    this.allowDislike = true,
    this.allowComment = true,
    this.allowReply = true,
    this.allowShare = true,
  });

  FeedInteractionSettings copyWith({
    bool? allowLike,
    bool? allowDislike,
    bool? allowComment,
    bool? allowReply,
    bool? allowShare,
  }) {
    return FeedInteractionSettings(
      allowLike: allowLike ?? this.allowLike,
      allowDislike: allowDislike ?? this.allowDislike,
      allowComment: allowComment ?? this.allowComment,
      allowReply: allowReply ?? this.allowReply,
      allowShare: allowShare ?? this.allowShare,
    );
  }

  @override
  List<Object?> get props => [
    allowLike,
    allowDislike,
    allowComment,
    allowReply,
    allowShare,
  ];
}

class FeedPollOptionEntity extends Equatable {
  final int index;
  final String label;
  final int votes;
  final int percent;

  const FeedPollOptionEntity({
    required this.index,
    required this.label,
    this.votes = 0,
    this.percent = 0,
  });

  @override
  List<Object?> get props => [index, label, votes, percent];
}

class FeedPollEntity extends Equatable {
  final List<FeedPollOptionEntity> options;
  final int totalVoters;
  final bool isMultiple;
  final FeedMediaEntity? image;
  final List<int> myVotes;
  final bool hasVoted;

  const FeedPollEntity({
    required this.options,
    this.totalVoters = 0,
    this.isMultiple = false,
    this.image,
    this.myVotes = const [],
    this.hasVoted = false,
  });

  int percentOf(int optionIndex) {
    for (final opt in options) {
      if (opt.index == optionIndex) return opt.percent;
    }
    return 0;
  }

  @override
  List<Object?> get props => [
    options,
    totalVoters,
    isMultiple,
    image,
    myVotes,
    hasVoted,
  ];
}

class FeedLinkEntity extends Equatable {
  final String url;
  final String platform;
  final String? channel;
  final String title;
  final String? description;

  const FeedLinkEntity({
    required this.url,
    required this.platform,
    this.channel,
    required this.title,
    this.description,
  });

  String get source => platform;
  String? get sourceLabel => channel;
  bool get isYoutube => platform == 'youtube';

  @override
  List<Object?> get props => [url, platform, channel, title, description];
}

class FeedPostEntity extends Equatable {
  final int id;
  final FeedPostType type;
  final FeedPostStatus status;
  final FeedAuthorEntity author;
  final FeedTownshipEntity? township;

  /// Caption/pertanyaan. Bagian yang diapit `**` ditampilkan tebal.
  final String text;

  /// Caption khusus saat dibagikan (`caption_share`). Null/kosong = pakai [text].
  final String? captionShare;

  /// Audience kiriman (`audience.type`). Selain `all` = kiriman tidak untuk semua orang.
  final FeedAudienceType audienceType;
  final String? label;
  final String? project;
  final List<FeedMediaEntity> media;
  final FeedPollEntity? poll;
  final FeedLinkEntity? link;
  final FeedInteractionSettings settings;

  /// Waktu tayang (published/scheduled), waktu dikirim (review/rejected), atau terakhir diubah (draft).
  final DateTime publishAt;
  final DateTime? submittedAt;

  /// Sudah termasuk reaksi user sendiri.
  final int likeCount;
  final int dislikeCount;
  final FeedReaction myReaction;
  final int commentCount;
  final FeedCommentEntity? latestComment;
  final String? rejectReason;
  /// Keputusan review terakhir ('approve' | 'schedule' | 'reject'), siapa yang memutuskan dan kapan.
  final String? reviewDecision;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final bool isPinned;

  /// Sematan di profil sales (maks. 3). Hanya untuk kiriman sendiri.
  final bool profilePinned;
  final bool isMine;
  /// Jumlah laporan terbuka (hanya terisi untuk approver di daftar Feeds).
  final int reportCount;
  /// Daftar laporan terbuka beserta pelapor (hanya untuk approver di detail kiriman).
  final List<FeedReportNote> reports;
  /// Sudah saya laporkan (status laporan apa pun): tombol Laporkan nonaktif.
  final bool reportedByMe;
  final bool fromAdminWeb;

  const FeedPostEntity({
    required this.id,
    required this.type,
    required this.status,
    required this.author,
    this.township,
    this.text = '',
    this.captionShare,
    this.audienceType = FeedAudienceType.all,
    this.label,
    this.project,
    this.media = const [],
    this.poll,
    this.link,
    this.settings = const FeedInteractionSettings(),
    required this.publishAt,
    this.submittedAt,
    this.likeCount = 0,
    this.dislikeCount = 0,
    this.myReaction = FeedReaction.none,
    this.commentCount = 0,
    this.latestComment,
    this.rejectReason,
    this.reviewDecision,
    this.reviewedBy,
    this.reviewedAt,
    this.isPinned = false,
    this.profilePinned = false,
    this.isMine = false,
    this.reportCount = 0,
    this.reports = const [],
    this.reportedByMe = false,
    this.fromAdminWeb = false,
  });

  String get plainText => type == FeedPostType.link
      ? (link?.title ?? '')
      : text.replaceAll('**', '').replaceAll('__', '');

  /// Caption yang ikut saat dibagikan: [captionShare] kalau terisi, selain itu [plainText].
  String get plainShareText {
    final share = captionShare?.trim() ?? '';
    if (share.isEmpty) return plainText;
    return share.replaceAll('**', '').replaceAll('__', '');
  }

  /// Untuk link YouTube tanpa upload manual, backend sudah mengisi [media] dengan thumbnail YouTube.
  FeedMediaEntity? get thumbnail =>
      media.isNotEmpty ? media.first : poll?.image;

  FeedPostEntity copyWith({
    int? likeCount,
    int? dislikeCount,
    FeedReaction? myReaction,
    int? commentCount,
    FeedPollEntity? poll,
    bool? isPinned,
    bool? profilePinned,
    FeedCommentEntity? latestComment,
  }) {
    return FeedPostEntity(
      id: id,
      type: type,
      status: status,
      author: author,
      township: township,
      text: text,
      captionShare: captionShare,
      audienceType: audienceType,
      label: label,
      project: project,
      media: media,
      poll: poll ?? this.poll,
      link: link,
      settings: settings,
      publishAt: publishAt,
      submittedAt: submittedAt,
      likeCount: likeCount ?? this.likeCount,
      dislikeCount: dislikeCount ?? this.dislikeCount,
      myReaction: myReaction ?? this.myReaction,
      commentCount: commentCount ?? this.commentCount,
      latestComment: latestComment ?? this.latestComment,
      rejectReason: rejectReason,
      reviewDecision: reviewDecision,
      reviewedBy: reviewedBy,
      reviewedAt: reviewedAt,
      isPinned: isPinned ?? this.isPinned,
      profilePinned: profilePinned ?? this.profilePinned,
      isMine: isMine,
      reportCount: reportCount,
      reports: reports,
      reportedByMe: reportedByMe,
      fromAdminWeb: fromAdminWeb,
    );
  }

  @override
  List<Object?> get props => [
    id,
    type,
    status,
    author,
    township,
    text,
    label,
    project,
    media,
    poll,
    link,
    settings,
    publishAt,
    submittedAt,
    likeCount,
    dislikeCount,
    myReaction,
    commentCount,
    latestComment,
    rejectReason,
    reviewDecision,
    reviewedBy,
    reviewedAt,
    isPinned,
    profilePinned,
    isMine,
    reportCount,
    reports,
    reportedByMe,
    fromAdminWeb,
  ];
}

/// Wrapper paginasi feed.
class FeedPageEntity extends Equatable {
  /// Urutan Home final dari server (kiriman + Wall of Fame). Klien hanya menampilkan urutan ini.
  final List<HomeRefEntity> home;
  final List<FeedPostEntity> pinned;
  final List<FeedPostEntity> items;
  /// Kartu Wall of Fame yang cocok dengan pencarian (hanya terisi dari pencarian).
  final List<FameListCardEntity> fame;
  /// Orang yang cocok dengan pencarian (tab Semua saja; maks. 20, halaman pertama).
  final List<FeedSearchPersonEntity> people;
  final int currentPage;
  final int perPage;
  final int total;
  final bool hasMore;

  const FeedPageEntity({
    this.home = const [],
    this.pinned = const [],
    required this.items,
    this.fame = const [],
    this.people = const [],
    this.currentPage = 1,
    this.perPage = 10,
    this.total = 0,
    this.hasMore = false,
  });

  bool get hasNextPage => hasMore;
  int get lastPage => perPage > 0 ? ((total + perPage - 1) ~/ perPage) : 1;

  @override
  List<Object?> get props => [
    home,
    pinned,
    items,
    fame,
    people,
    currentPage,
    perPage,
    total,
    hasMore,
  ];
}
