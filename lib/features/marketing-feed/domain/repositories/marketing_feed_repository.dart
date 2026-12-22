import 'package:progress_group/features/marketing-feed/domain/entities/feed_stats_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/my_profile_entity.dart';
import 'package:dartz/dartz.dart';
import 'package:progress_group/core/network/marketing_feed_exception.dart';
import 'package:progress_group/features/marketing-feed/data/datasources/marketing_feed_remote_datasource.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_program_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_manage_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/personal_funnel_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/save_feed_post_params.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/wall_of_fame_entity.dart';

abstract class MarketingFeedRepository {
  Future<Either<String, FeedPageEntity>> getFeedPosts({int page, int perPage});
  Future<Either<String, FeedPostEntity>> getFeedPost(int postId);
  Future<Either<String, List<WallOfFameLevelEntity>>> getWallOfFame();
  Future<Either<String, PersonalFunnelEntity>> getPersonalFunnel();
  Future<Either<String, PostReactionResult>> reactToPost(
    int postId,
    FeedReaction reaction,
  );
  Future<Either<String, FeedPollEntity>> votePoll(
    int postId,
    List<int> optionIndexes,
  );
  Future<Either<String, FeedCommentPageEntity>> getComments(
    int postId, {
    int page,
    int perPage,
  });
  Future<Either<String, FeedCommentEntity>> addComment(
    int postId,
    String text, {
    int? parentId,
  });
  Future<Either<String, CommentLikeResult>> toggleCommentLike(
    int commentId, {
    required bool currentlyLiked,
  });
  Future<Either<MarketingFeedException, FeedPostEntity>> shareMoment(
    ShareFeedMomentParams params,
  );
  /// Izin audience dan posting atas nama dari me/abilities.
  Future<Either<MarketingFeedException, FeedAbilities>> getAbilities();
  /// Pilihan audience: township, tim, subtree (pohon), dan user. Lihat docs/marketing-feed-audience-api-contract.md.
  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> getAudienceTownships({String? q});
  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> getAudienceTeams({int? townshipId, String? q});
  Future<Either<MarketingFeedException, List<FeedAudienceTreeNode>>> getAudienceSubtreeRoots({
    int? townshipId,
    int? teamId,
    String? q,
  });
  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> getAudienceUsers({
    int? townshipId,
    int? teamId,
    int? subtreeRootId,
    String? q,
    bool postedAs = false,
  });
  Future<Either<String, FeedPageEntity>> getMySubmissions({
    int page,
    int perPage,
    String? status,
  });
  /// Judul, deskripsi, dan gambar dari URL, untuk mengisi form link otomatis.
  Future<Either<String, Map<String, dynamic>>> getLinkMeta(String url);

  /// Setujui langsung tayang (approve), jadwalkan (schedule + publishAt), atau tolak (reject + alasan) kiriman sales.
  Future<Either<String, void>> decideReview(int postId, String decision, {String? reason, String? publishAt});

  /// Polling ringan: hitungan like/komentar + komentar terbaru untuk kiriman yang sedang terlihat.
  Future<Either<String, List<FeedStatsEntity>>> getFeedStats(List<int> ids);

  Future<Either<String, MyProfileEntity>> getMyProfile({
    int? userId,
    String tab,
    int page,
    int perPage,
  });

  Future<Either<String, FeedPageEntity>> searchFeedPosts({
    required String q,
    int page,
    int perPage,
    String tab,
  });

  Future<Either<String, FeedSearchPeoplePageEntity>> searchFeedPeople({
    required String q,
    int page,
    int perPage,
  });

  Future<Either<String, void>> setProfilePin(
    int postId, {
    required bool pinned,
  });

  Future<Either<String, List<FameProgramEntity>>> getFamePrograms();
  Future<Either<String, FameAccessEntity>> getFameAccess();
  Future<Either<String, List<FameManageProgramEntity>>> getFameManage();
  Future<Either<String, List<FameCandidateEntity>>> getFameCandidates();
  Future<Either<String, List<FameKategoriOption>>> getFameKategori();

  // Wall of Fame: like/dislike dan komentar kartu (sama seperti kiriman biasa).
  Future<Either<String, PostReactionResult>> reactFameCard(
    int cardId,
    FeedReaction reaction,
  );
  Future<Either<String, FeedCommentPageEntity>> getFameComments(
    int cardId, {
    int page = 1,
  });
  Future<Either<String, FeedCommentEntity>> addFameComment(
    int cardId,
    String text, {
    int? parentId,
  });
  Future<Either<String, CommentLikeResult>> toggleFameCommentLike(
    int commentId, {
    required bool currentlyLiked,
  });
  Future<Either<String, FameAdminCardEntity>> saveFameCard(
    FameCardParams params, {
    int? cardId,
  });
  Future<Either<String, FameAdminCardEntity>> setFameCardStatus(
    int cardId,
    String status,
    DateTime? publishAt,
  );
  Future<Either<String, void>> uploadFameCardMedia(
    int cardId,
    FeedMediaEntity media,
  );
  Future<Either<String, void>> deleteFameCardMedia(int cardId);
  Future<Either<String, void>> deleteFameCard(int cardId);

  // Moderator
  Future<Either<String, List<FeedPostEntity>>> getModeratorPosts();
  Future<Either<String, List<FeedPostEntity>>> getModeratorCalendar({
    required DateTime from,
    required DateTime to,
  });
  Future<Either<MarketingFeedException, FeedPostEntity>> savePost(
    SaveFeedPostParams params,
  );
  Future<Either<String, void>> moderatorAction(int postId, String action);

  /// Sembunyikan ('hide') atau tampilkan lagi ('unhide') komentar atau balasan.
  Future<Either<String, void>> moderatorCommentAction(int commentId, String action);

  /// Sembunyikan ('hide') atau tampilkan lagi ('unhide') komentar atau balasan fame.
  Future<Either<String, void>> moderatorCommentFameAction(int commentId, String action);

  /// Lapor kiriman (alasan + catatan opsional).
  Future<Either<String, void>> reportPost(int postId, String reason, String? note);

  /// Lapor kartu Wall of Fame (alasan + catatan opsional).
  Future<Either<String, void>> reportFameCard(int cardId, String reason, String? note);

  /// Keputusan approver: takedown atau dismiss. [kind] = post | fame.
  Future<Either<String, void>> decideReport(int id, String action, {String kind = 'post'});

  /// Daftar Feeds terpadu (semua tab & filter): status kosong = semua, sort latest | oldest | updated.
  Future<Either<String, FeedListPageEntity>> getFeedList({
    int page,
    int perPage,
    List<String> statuses,
    List<String> kinds,
    String q,
    String sort,
    bool reported,
  });

  /// Semua kiriman tayang (izin ApproveReject).
  Future<Either<String, List<FeedPostEntity>>> getPublishedPosts();
}
