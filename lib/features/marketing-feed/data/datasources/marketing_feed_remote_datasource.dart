import 'package:progress_group/features/marketing-feed/domain/entities/my_profile_entity.dart';
import 'package:progress_group/features/marketing-feed/data/models/my_profile_model.dart';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:intl/intl.dart';
import 'package:progress_group/core/network/marketing_feed_exception.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_comment_model.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_post_model.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_search_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'package:progress_group/features/marketing-feed/data/models/feed_list_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/data/models/personal_funnel_model.dart';
import 'package:progress_group/features/marketing-feed/data/models/wall_of_fame_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_stats_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_program_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/wall_of_fame_entity.dart';
import 'package:progress_group/features/marketing-feed/data/models/fame_program_model.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/save_feed_post_params.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_manage_entity.dart';
import 'package:progress_group/features/marketing-feed/data/models/fame_manage_model.dart';

class CommentLikeResult {
  final bool liked;
  final int likeCount;

  const CommentLikeResult({required this.liked, required this.likeCount});
}

class PostReactionResult {
  final FeedReaction myReaction;
  final int likes;
  final int dislikes;

  const PostReactionResult({
    required this.myReaction,
    required this.likes,
    required this.dislikes,
  });
}

abstract class MarketingFeedRemoteDataSource {
  /// GET /api/marketing-feed?page=&per_page=
  Future<FeedPageModel> getFeedPosts({int page = 1, int perPage = 10});

  /// GET /api/marketing-feed/{id}
  Future<FeedPostModel> getFeedPost(int postId);

  /// GET /api/marketing-feed/wall-of-fame
  Future<List<WallOfFameLevelModel>> getWallOfFame();

  /// GET /api/marketing-feed/my-funnel
  Future<PersonalFunnelModel> getPersonalFunnel();

  /// POST /api/marketing-feed/{id}/reaction atau DELETE
  Future<PostReactionResult> reactToPost(int postId, FeedReaction reaction);

  /// POST /api/marketing-feed/{id}/vote {options: [index]}
  Future<FeedPollModel> votePoll(int postId, List<int> optionIndexes);

  /// GET /api/marketing-feed/{id}/comments?page=&per_page=
  Future<FeedCommentPageEntity> getComments(
    int postId, {
    int page = 1,
    int perPage = 10,
  });

  /// POST /api/marketing-feed/{id}/comments {body, parent_id}
  Future<FeedCommentModel> addComment(int postId, String text, {int? parentId});

  /// POST /api/marketing-feed/comments/{commentId}/like atau DELETE
  Future<CommentLikeResult> toggleCommentLike(
    int commentId, {
    required bool currentlyLiked,
  });

  /// POST /api/marketing-feed/submit (multipart)
  Future<FeedPostModel> shareMoment(ShareFeedMomentParams params);

  /// GET /marketing-feed/me/abilities — `set_audience` dan `post_as_other` (boolean).
  Future<FeedAbilities> getAbilities();

  /// GET /marketing-feed/audience/townships — `items` [{id, name}], tanpa paginasi.
  Future<List<FeedAudienceOption>> getAudienceTownships({String? q});

  /// GET /marketing-feed/audience/teams — `items` [{id, name}]. `id` = sales_team_id.
  Future<List<FeedAudienceOption>> getAudienceTeams({int? townshipId, String? q});

  /// GET /marketing-feed/audience/subtree-roots — `tree` (grup tim berisi node sales). Tidak dipaginasi.
  Future<List<FeedAudienceTreeNode>> getAudienceSubtreeRoots({
    int? townshipId,
    int? teamId,
    String? q,
  });

  /// GET /marketing-feed/audience/users — `items` [{id, name, sales_person_id}]. `id` = user_id.
  /// [postedAs] = dropdown posting atas nama (purpose=posted_as): backend hanya mengembalikan user ber-PostAsMe.
  Future<List<FeedAudienceOption>> getAudienceUsers({
    int? townshipId,
    int? teamId,
    int? subtreeRootId,
    String? q,
    bool postedAs = false,
  });

  /// GET /api/marketing-feed/my-submissions?page=&per_page=
  Future<FeedPageModel> getMySubmissions({
    int page = 1,
    int perPage = 10,
    String? status,
  });

  /// GET /api/marketing-feed/list — daftar Feeds terpadu: status, kind (post|fame, kosong = semua), q, sort, page.
  Future<FeedListPageEntity> getFeedList({
    int page = 1,
    int perPage = 10,
    List<String> statuses = const [],
    List<String> kinds = const [],
    String q = '',
    String sort = 'latest',
    bool reported = false,
  });

  /// GET /api/marketing-feed/me/profile?tab=&page=&per_page= — profil sales sendiri (userId null) atau user lain.
  Future<MyProfileEntity> getMyProfile({
    int? userId,
    String tab = 'semua',
    int page = 1,
    int perPage = 10,
  });

  /// GET /api/marketing-feed/link-meta?url= — title, desc, image dari URL (isi form link otomatis).
  Future<Map<String, dynamic>> getLinkMeta(String url);

  /// POST moderator/reviews/{id}/decision — decision: approve | schedule | reject.
  /// publishAt ("yyyy-MM-dd HH:mm") wajib untuk schedule; reason wajib untuk reject.
  Future<void> decideReview(int postId, String decision, {String? reason, String? publishAt});

  /// GET /api/marketing-feed/search?q=&tab= — tab `all` (default) atau `posts`: kiriman (+ fame di `all`).
  Future<FeedPageModel> searchFeedPosts({
    required String q,
    int page = 1,
    int perPage = 10,
    String tab = 'all',
  });

  /// GET /api/marketing-feed/search?q=&tab=people — daftar orang (`items`: id, name, initials, photo_url, post_count).
  Future<FeedSearchPeoplePageEntity> searchFeedPeople({
    required String q,
    int page = 1,
    int perPage = 20,
  });

  /// GET /api/marketing-feed/stats?ids= — polling ringan untuk kiriman yang sedang terlihat.
  Future<List<FeedStatsEntity>> getFeedStats(List<int> ids);

  /// Wall of Fame — like / dislike kartu: POST wall-of-fame/cards/{id}/reaction (null = batal).
  Future<PostReactionResult> reactFameCard(int cardId, FeedReaction reaction);

  /// Wall of Fame — GET wall-of-fame/cards/{id}/comments?page=&per_page=
  Future<FeedCommentPageEntity> getFameComments(
    int cardId, {
    int page = 1,
    int perPage = 10,
  });

  /// Wall of Fame — POST wall-of-fame/cards/{id}/comments {body, parent_id}
  Future<FeedCommentModel> addFameComment(
    int cardId,
    String text, {
    int? parentId,
  });

  /// Wall of Fame — POST / DELETE wall-of-fame/comments/{commentId}/like
  Future<CommentLikeResult> toggleFameCommentLike(
    int commentId, {
    required bool currentlyLiked,
  });

  /// Moderator — GET /api/marketing-feed/moderator/posts: terjadwal & draft.
  Future<List<FeedPostModel>> getModeratorPosts();

  /// Moderator — GET /api/marketing-feed/moderator/calendar?from=&to= (Kalender Jadwal): terjadwal & tayang.
  Future<List<FeedPostModel>> getModeratorCalendar({
    required DateTime from,
    required DateTime to,
  });

  /// Moderator — POST /api/marketing-feed/moderator/posts (baru) atau /{id} (edit), multipart.
  Future<FeedPostModel> savePost(SaveFeedPostParams params);

  /// Moderator — POST /api/marketing-feed/moderator/posts/{id}/action {action: now|unsched|unpub|del}.
  Future<void> moderatorAction(int postId, String action);
  
/// Moderator — POST /api/marketing-feed/moderator/comments/{id}/action {action: hide|unhide|del}.
  /// Berlaku untuk komentar utama dan balasan (keduanya baris di tabel komentar).
  Future<void> moderatorCommentAction(int commentId, String action);

  /// Moderator — POST /api/marketing-feed/moderator/comments-feed/{id}/action {action: hide|unhide|del}.
  /// Berlaku untuk komentar utama dan balasan (keduanya baris di tabel komentar feed).
  Future<void> moderatorCommentFameAction(int commentId, String action);

  /// Lapor kiriman — POST /api/marketing-feed/{id}/report {reason, note}.
  Future<void> reportPost(int postId, String reason, String? note);

  /// Lapor kartu Wall of Fame — POST wall-of-fame/cards/{id}/report {reason, note}.
  Future<void> reportFameCard(int cardId, String reason, String? note);

  /// Approver — POST /api/marketing-feed/moderator/reports/{id}/decision {action: takedown|dismiss, kind: post|fame}.
  Future<void> decideReport(int id, String action, {String kind = 'post'});

  /// GET moderator/published — semua kiriman tayang (izin ApproveReject).
  Future<List<FeedPostModel>> getPublishedPosts();

  /// Sematkan / lepas kiriman di profil sales (maks. 3). PUT atau DELETE /marketing-feed/me/posts/{id}/profile-pin.
  Future<void> setProfilePin(int postId, {required bool pinned});

  /// Wall of Fame baru: GET /marketing-feed/wall-of-fame/programs.
  Future<List<FameProgramEntity>> getFamePrograms();

  /// Kelola Wall of Fame: GET /marketing-feed/wall-of-fame/access (can_edit, can_create_program).
  Future<FameAccessEntity> getFameAccess();

  /// GET /marketing-feed/wall-of-fame/manage — program + kartu (admin). 403 kalau tidak punya izin.
  Future<List<FameManageProgramEntity>> getFameManage();

  /// GET /marketing-feed/wall-of-fame/candidates — sales yang bisa dipilih sebagai juara.
  Future<List<FameCandidateEntity>> getFameCandidates();

  /// GET /marketing-feed/wall-of-fame/categories — kategori pemenang untuk dropdown (tanpa paginasi).
  Future<List<FameKategoriOption>> getFameKategori();

  /// POST /marketing-feed/wall-of-fame/cards (baru) atau POST .../cards/{id} (ubah), multipart.
  Future<FameAdminCardEntity> saveFameCard(
    FameCardParams params, {
    int? cardId,
  });

  /// POST /marketing-feed/wall-of-fame/cards/{id}/status {status, publish_at}.
  Future<FameAdminCardEntity> setFameCardStatus(
    int cardId,
    String status,
    DateTime? publishAt,
  );

  /// POST /marketing-feed/wall-of-fame/cards/{id}/media, multipart field `media`.
  Future<void> uploadFameCardMedia(int cardId, FeedMediaEntity media);

  /// DELETE /marketing-feed/wall-of-fame/cards/{id}/media.
  Future<void> deleteFameCardMedia(int cardId);

  /// DELETE /marketing-feed/wall-of-fame/cards/{id}.
  Future<void> deleteFameCard(int cardId);
}

/// File baru dari picker → MultipartFile. Di web filePath berupa blob URL dan dart:io tidak tersedia,
/// jadi pakai bytes. Null kalau media ini bukan file baru (media lama dari server).
Future<MultipartFile?> _multipartOf(FeedMediaEntity m, int index) async {
  if (!kIsWeb && m.filePath != null && m.filePath!.isNotEmpty) {
    final file = File(m.filePath!);
    if (await file.exists()) {
      final fileName =
          m.fileName ?? m.filePath!.split(Platform.pathSeparator).last;
      return MultipartFile.fromFile(m.filePath!, filename: fileName);
    }
  }
  if (m.bytes != null) {
    final ext = m.isVideo ? 'mp4' : 'jpg';
    return MultipartFile.fromBytes(
      m.bytes!,
      filename: m.fileName ?? 'media_$index.$ext',
    );
  }
  return null;
}

class MarketingFeedRemoteDataSourceImpl
    implements MarketingFeedRemoteDataSource {
  final Dio dio;

  MarketingFeedRemoteDataSourceImpl(this.dio);

  @override
  Future<FeedPageModel> getFeedPosts({int page = 1, int perPage = 10}) async {
    try {
      final response = await dio.get(
        '/marketing-feed',
        queryParameters: {'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPageModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil feed.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil feed.');
    }
  }

  @override
  Future<FeedPostModel> getFeedPost(int postId) async {
    try {
      final response = await dio.get('/marketing-feed/$postId');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPostModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Post tidak ditemukan.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Post tidak ditemukan.');
    }
  }

  @override
  Future<List<WallOfFameLevelModel>> getWallOfFame() async {
    try {
      final response = await dio.get('/marketing-feed/wall-of-fame');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final dataMap = Map<String, dynamic>.from(body['data'] as Map);
        final items = (dataMap['items'] as List<dynamic>? ?? const []);
        return items
            .map(
              (e) => WallOfFameLevelModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
      }
      return const [];
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil Wall of Fame.');
    }
  }

  @override
  Future<PersonalFunnelModel> getPersonalFunnel() async {
    try {
      final response = await dio.get('/marketing-feed/my-funnel');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        return PersonalFunnelModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      return const PersonalFunnelModel(periodLabel: '', stages: []);
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil Progress Kamu.');
    }
  }

  @override
  Future<PostReactionResult> reactToPost(
    int postId,
    FeedReaction reaction,
  ) async {
    try {
      final Response response;
      if (reaction == FeedReaction.none) {
        response = await dio.delete('/marketing-feed/$postId/reaction');
      } else {
        response = await dio.post(
          '/marketing-feed/$postId/reaction',
          data: {'reaction': reaction.name},
        );
      }
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final d = Map<String, dynamic>.from(body['data'] as Map);
        final myReactionStr = d['my_reaction'] as String?;
        final myReaction = myReactionStr == 'like'
            ? FeedReaction.like
            : myReactionStr == 'dislike'
            ? FeedReaction.dislike
            : FeedReaction.none;
        return PostReactionResult(
          myReaction: myReaction,
          likes: (d['likes'] as num?)?.toInt() ?? 0,
          dislikes: (d['dislikes'] as num?)?.toInt() ?? 0,
        );
      }
      throw parseMarketingFeedException(body, 'Gagal menyimpan reaksi.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal menyimpan reaksi.');
    }
  }

  @override
  Future<FeedPollModel> votePoll(int postId, List<int> optionIndexes) async {
    try {
      final response = await dio.post(
        '/marketing-feed/$postId/vote',
        data: {'options': optionIndexes},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPollModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengirim suara poll.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim suara poll.');
    }
  }

  @override
  Future<FeedCommentPageEntity> getComments(
    int postId, {
    int page = 1,
    int perPage = 10,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/$postId/comments',
        queryParameters: {'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedCommentModel.pageFromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil komentar.');
    }
  }

  @override
  Future<FeedCommentModel> addComment(
    int postId,
    String text, {
    int? parentId,
  }) async {
    try {
      final response = await dio.post(
        '/marketing-feed/$postId/comments',
        data: {'body': text, if (parentId != null) 'parent_id': parentId},
      );
      final body = response.data;
      if (body is Map &&
          (body['status'] == true || response.statusCode == 201) &&
          body['data'] != null) {
        return FeedCommentModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengirim komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim komentar.');
    }
  }

  @override
  Future<CommentLikeResult> toggleCommentLike(
    int commentId, {
    required bool currentlyLiked,
  }) async {
    try {
      final Response response;
      if (currentlyLiked) {
        response = await dio.delete('/marketing-feed/comments/$commentId/like');
      } else {
        response = await dio.post('/marketing-feed/comments/$commentId/like');
      }
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final d = Map<String, dynamic>.from(body['data'] as Map);
        return CommentLikeResult(
          liked: d['liked'] == true,
          likeCount: (d['like_count'] as num?)?.toInt() ?? 0,
        );
      }
      throw parseMarketingFeedException(body, 'Gagal menyukai komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal menyukai komentar.');
    }
  }

  @override
  Future<FeedAbilities> getAbilities() async {
    const fallback = 'Gagal memuat izin audience.';
    try {
      final response = await dio.get('/marketing-feed/me/abilities');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final d = Map<String, dynamic>.from(body['data'] as Map);
        return FeedAbilities(
          setAudience: d['set_audience'] == true,
          postAsOther: d['post_as_other'] == true,
        );
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  /// `items` dari endpoint audience. Tanpa `page`/`per_page`, server mengembalikan semua item.
  Future<List<Map<String, dynamic>>> _audienceItems(
    String path,
    Map<String, dynamic> query,
    String fallback,
  ) async {
    try {
      final response = await dio.get(path, queryParameters: query);
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final items = (body['data'] as Map)['items'] as List? ?? const [];
        return [
          for (final e in items)
            if (e is Map) Map<String, dynamic>.from(e),
        ];
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  /// Query tanpa nilai kosong. Null berarti tidak difilter.
  Map<String, dynamic> _audienceQuery({
    int? townshipId,
    int? teamId,
    int? subtreeRootId,
    String? q,
  }) => {
    if (townshipId != null) 'township_id': townshipId,
    if (teamId != null) 'team_id': teamId,
    if (subtreeRootId != null) 'subtree_root_id': subtreeRootId,
    if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
  };

  FeedAudienceOption _audienceOptionOf(Map<String, dynamic> m) =>
      FeedAudienceOption(
        id: (m['id'] as num).toInt(),
        name: (m['name'] ?? '') as String,
        salesPersonId: (m['sales_person_id'] as num?)?.toInt() ?? 0,
      );

  @override
  Future<List<FeedAudienceOption>> getAudienceTownships({String? q}) async => [
    for (final m in await _audienceItems(
      '/marketing-feed/audience/townships',
      _audienceQuery(q: q),
      'Gagal memuat daftar township.',
    ))
      _audienceOptionOf(m),
  ];

  @override
  Future<List<FeedAudienceOption>> getAudienceTeams({
    int? townshipId,
    String? q,
  }) async => [
    for (final m in await _audienceItems(
      '/marketing-feed/audience/teams',
      _audienceQuery(townshipId: townshipId, q: q),
      'Gagal memuat daftar tim.',
    ))
      _audienceOptionOf(m),
  ];

  FeedAudienceTreeNode _treeNodeOf(Map<String, dynamic> m) =>
      FeedAudienceTreeNode(
        key: (m['key'] ?? '') as String,
        id: (m['id'] as num?)?.toInt(),
        name: (m['name'] ?? '') as String,
        jabatan: m['jabatan'] as String?,
        userId: (m['user_id'] as num?)?.toInt(),
        value: m['value'] as String?,
        teamId: (m['team_id'] as num?)?.toInt(),
        selectable: m['selectable'] == true,
        isGroup: m['is_group'] == true,
        children: [
          for (final c in (m['children'] as List? ?? const []))
            if (c is Map) _treeNodeOf(Map<String, dynamic>.from(c)),
        ],
      );

  @override
  Future<List<FeedAudienceTreeNode>> getAudienceSubtreeRoots({
    int? townshipId,
    int? teamId,
    String? q,
  }) async {
    const fallback = 'Gagal memuat subtree.';
    try {
      final response = await dio.get(
        '/marketing-feed/audience/subtree-roots',
        queryParameters: _audienceQuery(
          townshipId: townshipId,
          teamId: teamId,
          q: q,
        ),
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final tree = (body['data'] as Map)['tree'] as List? ?? const [];
        return [
          for (final n in tree)
            if (n is Map) _treeNodeOf(Map<String, dynamic>.from(n)),
        ];
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  @override
  Future<List<FeedAudienceOption>> getAudienceUsers({
    int? townshipId,
    int? teamId,
    int? subtreeRootId,
    String? q,
    bool postedAs = false,
  }) async => [
    for (final m in await _audienceItems(
      '/marketing-feed/audience/users',
      {
        ..._audienceQuery(
          townshipId: townshipId,
          teamId: teamId,
          subtreeRootId: subtreeRootId,
          q: q,
        ),
        if (postedAs) 'purpose': 'posted_as',
      },
      'Gagal memuat daftar user.',
    ))
      _audienceOptionOf(m),
  ];

  /// Field audience untuk multipart. Hanya dipanggil kalau picker tampil (lihat aturan di dokumen Flutter).
  void _addAudienceFields(
    List<MapEntry<String, String>> fields,
    FeedAudienceSelection a,
  ) {
    fields.add(MapEntry('audience_type', a.type.wire));
    if (a.type == FeedAudienceType.team && a.salesTeamId != null) {
      fields.add(MapEntry('audience_sales_team_id', '${a.salesTeamId}'));
    }
    if (a.type == FeedAudienceType.subtree) {
      if (a.subtrees.isNotEmpty) {
        // Satu root sales: sales_person_id (+ sales_team_id). Root non-sales: user_id. Grup tim: team_id.
        for (var i = 0; i < a.subtrees.length; i++) {
          final p = a.subtrees[i];
          if (p.isTeam) {
            fields.add(MapEntry('audience_subtrees[$i][team_id]', '${p.teamId}'));
          } else if (p.isUser) {
            fields.add(MapEntry('audience_subtrees[$i][user_id]', '${p.userId}'));
          } else {
            fields.add(MapEntry('audience_subtrees[$i][sales_person_id]', '${p.salesPersonId}'));
            if (p.salesTeamId != null) {
              fields.add(MapEntry('audience_subtrees[$i][sales_team_id]', '${p.salesTeamId}'));
            }
          }
        }
      } else if (a.salesPersonId != null) {
        // Data lama: satu root tanpa daftar subtrees.
        fields.add(MapEntry('audience_sales_person_id', '${a.salesPersonId}'));
      }
    }
    if (a.type == FeedAudienceType.user) {
      for (final u in a.users) {
        fields.add(MapEntry('audience_user_ids[]', '${u.id}'));
      }
    }
  }

  @override
  Future<FeedPostModel> shareMoment(ShareFeedMomentParams params) async {
    try {
      final formData = FormData();
      // Jenis kiriman: post, poll, atau link (backend /submit menerima ketiganya).
      formData.fields.add(MapEntry('type', params.type.name));
      switch (params.type) {
        case FeedPostType.post:
          if (params.text.isNotEmpty) {
            formData.fields.add(MapEntry('text', params.text));
          }
        case FeedPostType.poll:
          formData.fields.add(MapEntry('question', params.text));
          for (final option in params.pollOptions) {
            formData.fields.add(MapEntry('options[]', option));
          }
          formData.fields.add(MapEntry('multiple', params.pollMultiple ? '1' : '0'));
        case FeedPostType.link:
          formData.fields.add(MapEntry('link[url]', params.linkUrl));
          formData.fields.add(MapEntry('link[channel]', params.linkChannel));
          formData.fields.add(MapEntry('link[title]', params.linkTitle));
          formData.fields.add(MapEntry('link[desc]', params.linkDescription));
      }
      final captionShare = params.captionShare;
      if (captionShare != null && captionShare.isNotEmpty) {
        formData.fields.add(MapEntry('caption_share', captionShare));
      }
      if (params.townshipId != null) {
        formData.fields.add(
          MapEntry('township_id', params.townshipId.toString()),
        );
      }

      // Audience dan posting atas nama hanya dikirim kalau pilihannya tampil (izin set_audience / post_as_other).
      final audience = params.audience;
      if (audience != null) _addAudienceFields(formData.fields, audience);
      if (params.postedAsUserId != null) {
        formData.fields.add(
          MapEntry('posted_as_user_id', '${params.postedAsUserId}'),
        );
      }

      // Status ditentukan server (permission SkipReview): submit = review atau langsung tayang, draft = draft.
      formData.fields.add(
        MapEntry('submit', params.asDraft ? 'draft' : 'review'),
      );
      final scheduledAt = params.scheduledAt;
      if (scheduledAt != null) {
        formData.fields.add(MapEntry('mode', 'later'));
        formData.fields.add(
          MapEntry(
            'publish_at',
            DateFormat('yyyy-MM-dd HH:mm').format(scheduledAt),
          ),
        );
      }

      String flag(bool v) => v ? '1' : '0';
      final s = params.settings;
      formData.fields.addAll([
        MapEntry('allow[like]', flag(s.allowLike)),
        MapEntry('allow[dislike]', flag(s.allowDislike)),
        MapEntry('allow[comment]', flag(s.allowComment)),
        MapEntry('allow[reply]', flag(s.allowComment && s.allowReply)),
        MapEntry('allow[share]', flag(s.allowShare)),
      ]);

      for (var i = 0; i < params.media.length; i++) {
        final file = await _multipartOf(params.media[i], i);
        if (file != null) formData.files.add(MapEntry('media[]', file));
      }
      // Diagnosa "dua file jadi teks saja": bandingkan jumlah media di app dengan file yang masuk ke request.
      debugPrint(
        '[MarketingFeed] share: media=${params.media.length} '
        'files=${formData.files.length} type=${params.type.name}',
      );

      final response = await dio.post(
        '/marketing-feed/submit',
        data: formData,
        // Multipart dikirim langsung (tanpa proxy /px) — proxy menyatukan field ber-key sama
        // (`media[]`) dan membengkakkan body jadi base64.
        options: Options(
          extra: {'skipEncryption': true},
          sendTimeout: const Duration(minutes: 5),
        ),
        onSendProgress: params.onProgress,
      );

      final body = response.data;
      if (body is Map &&
          (body['status'] == true || response.statusCode == 201) &&
          body['data'] != null) {
        return FeedPostModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengirim momen.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim momen.');
    }
  }

  @override
  Future<FeedPageModel> getMySubmissions({
    int page = 1,
    int perPage = 10,
    String? status,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/my-submissions',
        queryParameters: {
          'page': page,
          'per_page': perPage,
          if (status != null) 'status': status,
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPageModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil kiriman saya.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil kiriman saya.');
    }
  }

  @override
  Future<FeedListPageEntity> getFeedList({
    int page = 1,
    int perPage = 10,
    List<String> statuses = const [],
    List<String> kinds = const [],
    String q = '',
    String sort = 'latest',
    bool reported = false,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/list',
        queryParameters: {
          'page': page,
          'per_page': perPage,
          'sort': sort,
          if (reported) 'reported': 1,
          if (statuses.isNotEmpty) 'status': statuses.join(','),
          if (kinds.isNotEmpty) 'kind': kinds.join(','),
          if (q.isNotEmpty) 'q': q,
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return parseFeedListPage(Map<String, dynamic>.from(body['data'] as Map));
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil daftar kiriman.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil daftar kiriman.');
    }
  }

  @override
  Future<FeedPageModel> searchFeedPosts({
    required String q,
    int page = 1,
    int perPage = 10,
    String tab = 'all',
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/search',
        queryParameters: {'q': q, 'tab': tab, 'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPageModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mencari kiriman.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mencari kiriman.');
    }
  }

  @override
  Future<FeedSearchPeoplePageEntity> searchFeedPeople({
    required String q,
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/search',
        queryParameters: {'q': q, 'tab': 'people', 'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedSearchPeoplePageModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mencari orang.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mencari orang.');
    }
  }

  @override
  Future<MyProfileEntity> getMyProfile({
    int? userId,
    String tab = 'semua',
    int page = 1,
    int perPage = 10,
  }) async {
    try {
      final response = await dio.get(
        userId == null
            ? '/marketing-feed/me/profile'
            : '/marketing-feed/users/$userId/profile',
        queryParameters: {'tab': tab, 'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return MyProfileModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil profil.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil profil.');
    }
  }

  @override
  Future<Map<String, dynamic>> getLinkMeta(String url) async {
    try {
      final response = await dio.get(
        '/marketing-feed/link-meta',
        queryParameters: {'url': url},
      );
      final body = response.data;
      // Respons endpoint ini JSON biasa: { title, desc, image } (atau { error }).
      if (body is Map && body['error'] == null) {
        return Map<String, dynamic>.from(body);
      }
      throw parseMarketingFeedException(body, 'Gagal membaca link.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal membaca link.');
    }
  }

  @override
  Future<void> decideReview(int postId, String decision, {String? reason, String? publishAt}) async {
    try {
      final response = await dio.post(
        '/marketing-feed/moderator/reviews/$postId/decision',
        data: {
          'decision': decision,
          if (reason != null) 'reason': reason,
          if (publishAt != null) 'publish_at': publishAt,
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal memproses persetujuan.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal memproses persetujuan.');
    }
  }

  @override
  Future<List<FeedStatsEntity>> getFeedStats(List<int> ids) async {
    try {
      final response = await dio.get(
        '/marketing-feed/stats',
        queryParameters: {'ids': ids.join(',')},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final items = data['items'] as List<dynamic>? ?? const [];
        return items.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          final latest = (m['latest_comments'] as List<dynamic>? ?? const []).map((c) {
            final cm = Map<String, dynamic>.from(c as Map);
            return FeedLatestCommentEntity(
              id: (cm['id'] as num).toInt(),
              authorName: (cm['author_name'] as String?) ?? 'User',
              body: (cm['body'] as String?) ?? '',
              createdAt: DateTime.parse(cm['created_at'] as String),
            );
          }).toList();
          final rawPoll = m['poll'] as Map<String, dynamic>?;
          final poll = rawPoll == null
              ? null
              : FeedPollStatsEntity(
                  totalVoters: (rawPoll['total_voters'] as num?)?.toInt() ?? 0,
                  hasVoted: rawPoll['has_voted'] as bool? ?? false,
                  myVotes: (rawPoll['my_votes'] as List<dynamic>? ?? const [])
                      .map((v) => (v as num).toInt())
                      .toList(),
                  options: (rawPoll['options'] as List<dynamic>? ?? const []).map((o) {
                    final om = Map<String, dynamic>.from(o as Map);
                    return FeedPollOptionStatsEntity(
                      index: (om['index'] as num).toInt(),
                      votes: (om['votes'] as num?)?.toInt() ?? 0,
                      percent: (om['percent'] as num?)?.toInt() ?? 0,
                    );
                  }).toList(),
                );
          return FeedStatsEntity(
            id: (m['id'] as num).toInt(),
            likes: (m['likes'] as num?)?.toInt() ?? 0,
            dislikes: (m['dislikes'] as num?)?.toInt() ?? 0,
            comments: (m['comments'] as num?)?.toInt() ?? 0,
            latestComments: latest,
            poll: poll,
          );
        }).toList();
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil statistik.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil statistik.');
    }
  }

  @override
  Future<List<FeedPostModel>> getModeratorPosts() async {
    try {
      final response = await dio.get('/marketing-feed/moderator/posts');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final items =
            (body['data'] as Map)['items'] as List<dynamic>? ?? const [];
        return items
            .map(
              (e) =>
                  FeedPostModel.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      }
      throw parseMarketingFeedException(
        body,
        'Gagal mengambil draft & konten terjadwal.',
      );
    } catch (e) {
      throw parseMarketingFeedException(
        e,
        'Gagal mengambil draft & konten terjadwal.',
      );
    }
  }

  @override
  Future<PostReactionResult> reactFameCard(
    int cardId,
    FeedReaction reaction,
  ) async {
    try {
      final response = await dio.post(
        '/marketing-feed/wall-of-fame/cards/$cardId/reaction',
        data: {
          'reaction': reaction == FeedReaction.none ? null : reaction.name,
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final d = Map<String, dynamic>.from(body['data'] as Map);
        final str = d['my_reaction'] as String?;
        return PostReactionResult(
          myReaction: str == 'like'
              ? FeedReaction.like
              : str == 'dislike'
              ? FeedReaction.dislike
              : FeedReaction.none,
          likes: (d['likes'] as num?)?.toInt() ?? 0,
          dislikes: (d['dislikes'] as num?)?.toInt() ?? 0,
        );
      }
      throw parseMarketingFeedException(body, 'Gagal menyimpan reaksi.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal menyimpan reaksi.');
    }
  }

  @override
  Future<FeedCommentPageEntity> getFameComments(
    int cardId, {
    int page = 1,
    int perPage = 10,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/wall-of-fame/cards/$cardId/comments',
        queryParameters: {'page': page, 'per_page': perPage},
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedCommentModel.pageFromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil komentar.');
    }
  }

  @override
  Future<FeedCommentModel> addFameComment(
    int cardId,
    String text, {
    int? parentId,
  }) async {
    try {
      final response = await dio.post(
        '/marketing-feed/wall-of-fame/cards/$cardId/comments',
        data: {'body': text, if (parentId != null) 'parent_id': parentId},
      );
      final body = response.data;
      if (body is Map &&
          (body['status'] == true || response.statusCode == 201) &&
          body['data'] != null) {
        return FeedCommentModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal mengirim komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim komentar.');
    }
  }

  @override
  Future<CommentLikeResult> toggleFameCommentLike(
    int commentId, {
    required bool currentlyLiked,
  }) async {
    try {
      final Response response;
      if (currentlyLiked) {
        response = await dio.delete(
          '/marketing-feed/wall-of-fame/comments/$commentId/like',
        );
      } else {
        response = await dio.post(
          '/marketing-feed/wall-of-fame/comments/$commentId/like',
        );
      }
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final d = Map<String, dynamic>.from(body['data'] as Map);
        return CommentLikeResult(
          liked: d['liked'] == true,
          likeCount: (d['like_count'] as num?)?.toInt() ?? 0,
        );
      }
      throw parseMarketingFeedException(body, 'Gagal menyukai komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal menyukai komentar.');
    }
  }

  @override
  Future<List<FeedPostModel>> getModeratorCalendar({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final response = await dio.get(
        '/marketing-feed/moderator/calendar',
        queryParameters: {
          'from': DateFormat('yyyy-MM-dd').format(from),
          'to': DateFormat('yyyy-MM-dd').format(to),
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final items =
            (body['data'] as Map)['items'] as List<dynamic>? ?? const [];
        return items
            .map(
              (e) =>
                  FeedPostModel.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      }
      throw parseMarketingFeedException(
        body,
        'Gagal mengambil kalender jadwal.',
      );
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil kalender jadwal.');
    }
  }

  @override
  Future<FeedPostModel> savePost(SaveFeedPostParams params) async {
    try {
      final formData = FormData();
      void field(String key, String value) =>
          formData.fields.add(MapEntry(key, value));
      String flag(bool v) => v ? '1' : '0';

      field('type', params.type.name);
      field('action', params.asDraft ? 'draft' : 'submit');
      final scheduledAt = params.scheduledAt;
      field('mode', scheduledAt != null ? 'later' : 'now');
      // jam dinding WIB → server Asia/Jakarta
      if (scheduledAt != null)
        field('publish_at', DateFormat('yyyy-MM-dd HH:mm').format(scheduledAt));
      if (params.townshipId != null)
        field('township_id', params.townshipId.toString());

      final s = params.settings;
      field('allow[like]', flag(s.allowLike));
      field('allow[dislike]', flag(s.allowDislike));
      field('allow[comment]', flag(s.allowComment));
      field('allow[reply]', flag(s.allowComment && s.allowReply));
      field('allow[share]', flag(s.allowShare));

      // Kosong dikirim juga supaya caption share lama ikut terhapus saat diubah.
      final captionShare = params.captionShare;
      if (captionShare != null) field('caption_share', captionShare);

      switch (params.type) {
        case FeedPostType.post:
          if (params.text.isNotEmpty) field('text', params.text);
        case FeedPostType.poll:
          field('question', params.text);
          for (final option in params.pollOptions) {
            field('options[]', option);
          }
          field('multiple', flag(params.pollMultiple));
        case FeedPostType.link:
          field('link[platform]', params.linkPlatform);
          field('link[url]', params.linkUrl);
          field('link[channel]', params.linkChannel);
          field('link[title]', params.linkTitle);
          field('link[desc]', params.linkDescription);
      }

      // Urutan carousel: "id:<media lama>" atau "new:<index media[]>". Media tanpa id & tanpa file
      // (mis. thumbnail YouTube otomatis dari backend) tidak dikirim.
      var newIndex = 0;
      for (var i = 0; i < params.media.length; i++) {
        final m = params.media[i];
        final file = await _multipartOf(m, i);
        if (file != null) {
          formData.files.add(MapEntry('media[]', file));
          field('media_order[]', 'new:${newIndex++}');
        } else if (m.id != null) {
          field('media_order[]', 'id:${m.id}');
        }
      }

      final postId = params.postId;
      final response = await dio.post(
        postId == null
            ? '/marketing-feed/moderator/posts'
            : '/marketing-feed/moderator/posts/$postId',
        data: formData,
        // Sama dengan shareMoment: multipart langsung tanpa proxy /px.
        options: Options(
          extra: {'skipEncryption': true},
          sendTimeout: const Duration(minutes: 5),
        ),
        onSendProgress: params.onProgress,
      );

      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return FeedPostModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, 'Gagal menyimpan konten.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal menyimpan konten.');
    }
  }

  @override
  Future<List<FameProgramEntity>> getFamePrograms() async {
    try {
      final response = await dio.get('/marketing-feed/wall-of-fame/programs');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        final items = (body['data'] as Map)['items'] as List? ?? const [];
        return parseFamePrograms(items);
      }
    } catch (_) {
      // Endpoint programs belum ada di backend (404). Lanjut ke fallback di bawah.
    }
    // Fallback: pakai /marketing-feed/wall-of-fame yang sudah tersedia, dipetakan jadi satu program.
    final levels = await getWallOfFame();
    return _programsFromLevels(levels);
  }

  /// Ambil `data` dari respons standar { status, message, data }; error dilempar sebagai MarketingFeedException.
  Future<dynamic> _fameGet(String path, String fallback) async {
    try {
      final response = await dio.get(path);
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        return body['data'];
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  @override
  Future<FameAccessEntity> getFameAccess() async {
    final data = await _fameGet(
      '/marketing-feed/wall-of-fame/access',
      'Gagal mengambil hak akses Wall of Fame.',
    );
    return parseFameAccess(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<List<FameManageProgramEntity>> getFameManage() async {
    final data = await _fameGet(
      '/marketing-feed/wall-of-fame/manage',
      'Gagal mengambil Wall of Fame.',
    );
    final items = (data as Map)['items'] as List? ?? const [];
    return parseFameManage(items);
  }

  @override
  Future<List<FameCandidateEntity>> getFameCandidates() async {
    final data = await _fameGet(
      '/marketing-feed/wall-of-fame/candidates',
      'Gagal mengambil daftar sales.',
    );
    final items = (data as Map)['items'] as List? ?? const [];
    return parseFameCandidates(items);
  }

  @override
  Future<List<FameKategoriOption>> getFameKategori() async {
    final data = await _fameGet(
      '/marketing-feed/wall-of-fame/categories',
      'Gagal mengambil daftar kategori.',
    );
    final items = (data as Map)['items'] as List? ?? const [];
    return parseFameKategori(items);
  }

  /// Field form kartu. Semua nilai dikirim sebagai string; juara dikirim dengan nama indeks winners[i][field].
  Map<String, String> _fameFields(FameCardParams p) {
    final fields = <String, String>{
      'kategori': p.kategori,
      'status': p.status,
      'caption': p.caption ?? '',
    };
    final captionShare = p.captionShare;
    if (captionShare != null) fields['caption_share'] = captionShare;
    // Kategori dari daftar dikirim sebagai id. Kategori ketikan baru dikirim sebagai teks (server mencari nama itu dulu).
    if (p.kategoriFameId != null) {
      fields['kategori_fame_id'] = '${p.kategoriFameId}';
    } else if (p.kategoriBaru != null && p.kategoriBaru!.isNotEmpty) {
      fields['kategori_baru'] = p.kategoriBaru!;
    }
    if (p.programId != null) fields['program_id'] = '${p.programId}';
    if (p.namaProgram != null && p.namaProgram!.isNotEmpty) {
      fields['nama_program'] = p.namaProgram!;
      fields['periode_label'] = p.periodeLabel ?? '';
    }
    if (p.publishAt != null) {
      fields['publish_at'] = DateFormat(
        'yyyy-MM-dd HH:mm',
      ).format(p.publishAt!);
    }
    for (var i = 0; i < p.winners.length; i++) {
      final w = p.winners[i];
      fields['winners[$i][user_id]'] = '${w.userId}';
      fields['winners[$i][ranking]'] = '${w.ranking}';
      fields['winners[$i][peringkat_label]'] = w.peringkatLabel ?? '';
      fields['winners[$i][posisi_label]'] = w.posisiLabel ?? '';
      fields['winners[$i][tim_label]'] = w.timLabel ?? '';
    }
    return fields;
  }

  @override
  Future<FameAdminCardEntity> saveFameCard(
    FameCardParams params, {
    int? cardId,
  }) async {
    const fallback = 'Gagal menyimpan Wall of Fame.';
    try {
      final formData = FormData.fromMap(_fameFields(params));
      // Picker audience tidak tampil = field tidak dikirim, audience kartu tetap.
      final audience = params.audience;
      if (audience != null) _addAudienceFields(formData.fields, audience);
      // Izin aksi sama bentuknya dengan kiriman feed (allow[like] dst., 1/0).
      final settings = params.settings;
      if (settings != null) {
        String flag(bool v) => v ? '1' : '0';
        formData.fields.addAll([
          MapEntry('allow[like]', flag(settings.allowLike)),
          MapEntry('allow[dislike]', flag(settings.allowDislike)),
          MapEntry('allow[comment]', flag(settings.allowComment)),
          MapEntry('allow[reply]', flag(settings.allowComment && settings.allowReply)),
          MapEntry('allow[share]', flag(settings.allowShare)),
        ]);
      }
      // Pilihan posting atas nama dihapus = nilai kosong (server membaca kosong sebagai null).
      if (params.sendPostedAs) {
        formData.fields.add(
          MapEntry(
            'posted_as_user_id',
            params.postedAsUserId == null ? '' : '${params.postedAsUserId}',
          ),
        );
      }
      final poster = params.poster;
      if (poster != null) {
        final file = await _multipartOf(poster, 0);
        if (file != null) formData.files.add(MapEntry('media', file));
      }
      final path = cardId == null
          ? '/marketing-feed/wall-of-fame/cards'
          : '/marketing-feed/wall-of-fame/cards/$cardId';
      final response = await dio.post(path, data: formData);
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        return parseFameAdminCard(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  @override
  Future<FameAdminCardEntity> setFameCardStatus(
    int cardId,
    String status,
    DateTime? publishAt,
  ) async {
    const fallback = 'Gagal mengubah status Wall of Fame.';
    try {
      final response = await dio.post(
        '/marketing-feed/wall-of-fame/cards/$cardId/status',
        data: {
          'status': status,
          if (publishAt != null)
            'publish_at': DateFormat('yyyy-MM-dd HH:mm').format(publishAt),
        },
      );
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        return parseFameAdminCard(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  @override
  Future<void> uploadFameCardMedia(int cardId, FeedMediaEntity media) async {
    const fallback = 'Gagal mengunggah poster Wall of Fame.';
    try {
      final file = await _multipartOf(media, 0);
      if (file == null) {
        throw const MarketingFeedException(
          message: 'File poster tidak bisa dibaca.',
        );
      }
      final formData = FormData();
      formData.files.add(MapEntry('media', file));
      final response = await dio.post(
        '/marketing-feed/wall-of-fame/cards/$cardId/media',
        data: formData,
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  @override
  Future<void> deleteFameCardMedia(int cardId) => _fameDelete(
    '/marketing-feed/wall-of-fame/cards/$cardId/media',
    'Gagal menghapus poster Wall of Fame.',
  );

  @override
  Future<void> deleteFameCard(int cardId) => _fameDelete(
    '/marketing-feed/wall-of-fame/cards/$cardId',
    'Gagal menghapus kartu Wall of Fame.',
  );

  Future<void> _fameDelete(String path, String fallback) async {
    try {
      final response = await dio.delete(path);
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, fallback);
    } catch (e) {
      throw parseMarketingFeedException(e, fallback);
    }
  }

  /// Satu program "Wall of Fame" berisi kategori per level (TOP GM/SM/SPV/SE).
  /// Juara #1 = ranking 1, peringkat lain di [WallOfFameLevelEntity.runnersUp] = ranking 2 dst.
  List<FameProgramEntity> _programsFromLevels(
    List<WallOfFameLevelEntity> levels,
  ) {
    if (levels.isEmpty) return const [];

    FameEntryEntity toEntry(
      WallOfFameEntryEntity e,
      String level,
      int ranking,
      int id,
    ) {
      final media = e.media;
      // Data lama per orang: satu kartu = satu juara.
      return FameEntryEntity(
        id: e.id ?? id,
        programId: 0,
        programName: 'Wall of Fame',
        kategori: level,
        caption: e.highlight,
        mediaType: media == null || media.url == null
            ? null
            : (media.isVideo ? 'video' : 'image'),
        mediaUrl: media?.url,
        winners: [
          FameWinnerEntity(
            userId: 0,
            name: e.name,
            initials: e.initials ?? '',
            photoUrl: e.photoUrl,
            ranking: ranking,
            posisiLabel: e.info,
          ),
        ],
        juaraCount: 1,
        summary: '1 JUARA',
        topRank: ranking,
      );
    }

    final categories = <FameCategoryEntity>[];
    for (var i = 0; i < levels.length; i++) {
      final level = levels[i];
      final entries = <FameEntryEntity>[
        toEntry(level.champion, level.level, 1, i * 100),
        for (var j = 0; j < level.runnersUp.length; j++)
          toEntry(level.runnersUp[j], level.level, j + 2, i * 100 + j + 1),
      ];
      categories.add(
        FameCategoryEntity(kategori: level.level, entries: entries),
      );
    }

    return [
      FameProgramEntity(
        id: 0,
        namaProgram: 'Wall of Fame',
        categories: categories,
      ),
    ];
  }

  @override
  Future<void> setProfilePin(int postId, {required bool pinned}) async {
    try {
      final path = '/marketing-feed/me/posts/$postId/profile-pin';
      final response = pinned ? await dio.put(path) : await dio.delete(path);
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal mengubah sematan profil.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengubah sematan profil.');
    }
  }

  @override
  Future<List<FeedPostModel>> getPublishedPosts() async {
    try {
      final response = await dio.get('/marketing-feed/moderator/published');
      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] != null) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        return (data['items'] as List<dynamic>? ?? const [])
            .map((e) => FeedPostModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      throw parseMarketingFeedException(body, 'Gagal mengambil kiriman tayang.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengambil kiriman tayang.');
    }
  }

  @override
  Future<void> moderatorAction(int postId, String action) async {
    try {
      final response = await dio.post(
        '/marketing-feed/moderator/posts/$postId/action',
        data: {'action': action},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal memproses konten.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal memproses konten.');
    }
  }

  @override
  Future<void> moderatorCommentAction(int commentId, String action) async {
    try {
      final response = await dio.post(
        '/marketing-feed/moderator/comments/$commentId/action',
        data: {'action': action},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal memproses komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal memproses komentar.');
    }
  }

  @override
  Future<void> moderatorCommentFameAction(int commentId, String action) async {
    try {
      final response = await dio.post(
        '/marketing-feed/moderator/fame-comments/$commentId/action',
        data: {'action': action},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal memproses komentar.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal memproses komentar.');
    }
  }

  @override
  Future<void> reportPost(int postId, String reason, String? note) async {
    try {
      final response = await dio.post(
        '/marketing-feed/$postId/report',
        data: {'reason': reason, if (note != null && note.isNotEmpty) 'note': note},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal mengirim laporan.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim laporan.');
    }
  }

  @override
  Future<void> reportFameCard(int cardId, String reason, String? note) async {
    try {
      final response = await dio.post(
        '/marketing-feed/wall-of-fame/cards/$cardId/report',
        data: {'reason': reason, if (note != null && note.isNotEmpty) 'note': note},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal mengirim laporan.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal mengirim laporan.');
    }
  }

  @override
  Future<void> decideReport(int id, String action, {String kind = 'post'}) async {
    try {
      final response = await dio.post(
        '/marketing-feed/moderator/reports/$id/decision',
        data: {'action': action, 'kind': kind},
      );
      final body = response.data;
      if (body is Map && body['status'] == true) return;
      throw parseMarketingFeedException(body, 'Gagal memproses laporan.');
    } catch (e) {
      throw parseMarketingFeedException(e, 'Gagal memproses laporan.');
    }
  }
}
