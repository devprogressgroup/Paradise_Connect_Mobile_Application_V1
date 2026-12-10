import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/features/marketing-feed/data/datasources/marketing_feed_remote_datasource.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/repositories/marketing_feed_repository.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_feed_post_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_feed_posts_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_my_submissions_usecase.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_live/feed_live_stats.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/set_profile_pin_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_fame_programs_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_personal_funnel_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/get_wall_of_fame_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/react_feed_post_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/vote_feed_poll_usecase.dart';
import 'marketing_feed_state.dart';

/// State halaman Home (Marketing Feed): kartu Progress Kamu, Wall of Fame, konten disematkan,
/// dan aliran feed terbaru.
class MarketingFeedCubit extends Cubit<MarketingFeedState> {
  final GetFeedPostsUseCase getFeedPostsUseCase;
  final GetFeedPostUseCase getFeedPostUseCase;
  final GetPersonalFunnelUseCase getPersonalFunnelUseCase;
  final GetWallOfFameUseCase getWallOfFameUseCase;
  final ReactFeedPostUseCase reactFeedPostUseCase;
  final VoteFeedPollUseCase voteFeedPollUseCase;
  final GetMySubmissionsUseCase getMySubmissionsUseCase;
  final SetProfilePinUseCase setProfilePinUseCase;
  final GetFameProgramsUseCase getFameProgramsUseCase;
  final MarketingFeedRepository repository;

  MarketingFeedCubit({
    required this.getFeedPostsUseCase,
    required this.getFeedPostUseCase,
    required this.getPersonalFunnelUseCase,
    required this.getWallOfFameUseCase,
    required this.reactFeedPostUseCase,
    required this.voteFeedPollUseCase,
    required this.getMySubmissionsUseCase,
    required this.setProfilePinUseCase,
    required this.getFameProgramsUseCase,
    required this.repository,
  }) : super(const MarketingFeedState());

  /// Like / dislike kartu Wall of Fame. Balikan: pesan error, atau hasil terbaru (hitungan + reaksi saya).
  Future<Either<String, PostReactionResult>> reactFameCard(
    int cardId,
    FeedReaction reaction,
  ) => repository.reactFameCard(cardId, reaction);

  Future<void> fetch() async {
    emit(state.copyWith(status: MarketingFeedStatus.loading));

    final postsFuture = getFeedPostsUseCase(page: 1);
    final funnelFuture = getPersonalFunnelUseCase();
    final fameFuture = getWallOfFameUseCase();
    final famePrgFuture = getFameProgramsUseCase();

    final postsResult = await postsFuture;
    final funnel = (await funnelFuture).fold(
      (_) => state.funnel,
      (data) => data,
    );
    final fame = (await fameFuture).fold(
      (_) => state.wallOfFame,
      (data) => data,
    );
    final famePrograms = (await famePrgFuture).fold(
      (_) => state.famePrograms,
      (data) => data,
    );

    postsResult.fold(
      (message) => emit(
        state.copyWith(
          status: MarketingFeedStatus.error,
          funnel: funnel,
          wallOfFame: fame,
          famePrograms: famePrograms,
          errorMessage: message,
        ),
      ),
      (data) => emit(
        MarketingFeedState(
          status: MarketingFeedStatus.loaded,
          pinnedPosts: data.pinned,
          posts: data.items,
          homeOrder: data.home,
          funnel: funnel,
          wallOfFame: fame,
          famePrograms: famePrograms,
          currentPage: data.currentPage,
          lastPage: data.lastPage,
          hasMore: data.hasMore,
        ),
      ),
    );
  }

  Future<void> loadMore() async {
    if (state.status == MarketingFeedStatus.loadingMore || !state.hasMore)
      return;

    emit(state.copyWith(status: MarketingFeedStatus.loadingMore));
    final result = await getFeedPostsUseCase(page: state.currentPage + 1);
    result.fold(
      // Tetap `loaded` supaya scroll berikutnya mencoba lagi; daftar yang sudah ada tidak hilang.
      (message) => emit(
        state.copyWith(
          status: MarketingFeedStatus.loaded,
          errorMessage: message,
        ),
      ),
      (data) => emit(
        state.copyWith(
          status: MarketingFeedStatus.loaded,
          posts: [...state.posts, ...data.items],
          homeOrder: [...state.homeOrder, ...data.home],
          currentPage: data.currentPage,
          lastPage: data.lastPage,
          hasMore: data.hasMore,
        ),
      ),
    );
  }

  /// Ambil ulang satu post (mis. setelah sheet komentar ditutup atau notif dibuka)
  /// tanpa memuat ulang seluruh feed.
  Future<void> reloadPost(int postId) async {
    await getPost(postId);
  }

  /// Detail satu post (halaman detail / notifikasi). Salinan di feed ikut diperbarui.
  Future<Either<String, FeedPostEntity>> getPost(int postId) async {
    final result = await getFeedPostUseCase(postId);
    result.fold((_) {}, _replacePost);
    return result;
  }

  /// Kiriman "Bagikan Momen" milik user (semua status review).
  /// Sematkan / lepas di profil. Balik null jika berhasil, atau pesan error.
  Future<String?> setProfilePin(int postId, {required bool pinned}) async {
    final result = await setProfilePinUseCase(postId, pinned: pinned);
    return result.fold((error) => error, (_) => null);
  }

  Future<Either<String, FeedPageEntity>> getMySubmissions({
    int page = 1,
    String? status,
  }) => getMySubmissionsUseCase(page: page, status: status);

  /// Kirim reaksi untuk post yang dipegang halaman lain (detail) — optimistic update & rollback
  /// diurus pemanggil; salinan di feed disamakan dengan angka server.
  Future<Either<String, PostReactionResult>> sendReaction(
    int postId,
    FeedReaction next,
  ) async {
    final result = await reactFeedPostUseCase(postId, next);
    result.fold((_) {}, (res) {
      final current = _findPost(postId);
      if (current != null) {
        _replacePost(
          current.copyWith(
            myReaction: res.myReaction,
            likeCount: res.likes,
            dislikeCount: res.dislikes,
          ),
        );
      }
    });
    return result;
  }

  /// Like/dislike — langsung tampil di UI (optimistic), disinkronkan dengan angka server
  /// atau di-rollback kalau gagal.
  Future<String?> react(int postId, FeedReaction tapped) async {
    final before = _findPost(postId);
    if (before == null) return null;

    final next = before.myReaction == tapped ? FeedReaction.none : tapped;

    int count(int current, FeedReaction type) =>
        current - (before.myReaction == type ? 1 : 0) + (next == type ? 1 : 0);

    final optimistic = before.copyWith(
      myReaction: next,
      likeCount: count(before.likeCount, FeedReaction.like),
      dislikeCount: count(before.dislikeCount, FeedReaction.dislike),
    );
    _replacePost(optimistic);
    FeedLiveStats.instance.markLocalChange(postId);

    final result = await reactFeedPostUseCase(postId, next);
    return result.fold(
      (message) {
        _replacePost(before);
        return message;
      },
      (res) {
        final synced = before.copyWith(
          myReaction: res.myReaction,
          likeCount: res.likes,
          dislikeCount: res.dislikes,
        );
        _replacePost(synced);
        FeedLiveStats.instance.markLocalChange(postId);
        return null;
      },
    );
  }

  /// Kirim jawaban poll. Balikan: pesan error, atau null kalau sukses.
  Future<String?> vote(int postId, List<int> optionIndexes) async {
    final result = await submitVote(postId, optionIndexes);
    return result.fold((message) => message, (_) => null);
  }

  /// Aksi moderator dari Home: 'del' = hapus, 'unpub' = turunkan tayang. Kiriman yang berhasil
  /// langsung dibuang dari daftar. Balikan: pesan error atau null.
  Future<String?> moderate(int postId, String action) async {
    final result = await repository.moderatorAction(postId, action);
    return result.fold(
      (message) => message,
      (_) {
        emit(
          state.copyWith(
            pinnedPosts: state.pinnedPosts.where((p) => p.id != postId).toList(),
            posts: state.posts.where((p) => p.id != postId).toList(),
          ),
        );
        return null;
      },
    );
  }

  /// Moderator: hapus kartu Wall of Fame dari Home. Kartu yang berhasil dibuang dari urutan Home.
  Future<String?> deleteFame(int cardId) async {
    final result = await repository.deleteFameCard(cardId);
    return result.fold(
      (message) => message,
      (_) {
        _removeFameFromHome(cardId);
        return null;
      },
    );
  }

  /// Moderator: turunkan kartu Wall of Fame dari tayang (kembali ke draf), lalu lepas dari Home.
  Future<String?> unpublishFame(int cardId) async {
    final result = await repository.setFameCardStatus(cardId, 'draft', null);
    return result.fold(
      (message) => message,
      (_) {
        _removeFameFromHome(cardId);
        return null;
      },
    );
  }

  void _removeFameFromHome(int cardId) {
    emit(
      state.copyWith(
        homeOrder: state.homeOrder
            .where((r) => !(r.type == 'fame' && r.id == cardId))
            .toList(),
      ),
    );
  }

  /// Keputusan approver untuk kiriman yang sedang ditinjau (dipakai di detail).
  /// Status kiriman berubah di server, jadi pemanggil memuat ulang datanya. Balikan: pesan error atau null.
  Future<String?> decide(
    int postId,
    String decision, {
    String? reason,
    String? publishAt,
  }) async {
    final result = await repository.decideReview(
      postId,
      decision,
      reason: reason,
      publishAt: publishAt,
    );
    return result.fold((message) => message, (_) => null);
  }

  /// Kirim jawaban poll dan kembalikan poll terbaru dari server; salinan di feed ikut diperbarui.
  Future<Either<String, FeedPollEntity>> submitVote(
    int postId,
    List<int> optionIndexes,
  ) async {
    final result = await voteFeedPollUseCase(postId, optionIndexes);
    result.fold((_) {}, (newPoll) {
      final target = _findPost(postId);
      if (target != null) _replacePost(target.copyWith(poll: newPoll));
      // Data polling yang sudah berjalan sebelum vote ini tidak boleh menimpa hasil vote barusan.
      FeedLiveStats.instance.markLocalChange(postId);
    });
    return result;
  }

  FeedPostEntity? _findPost(int postId) {
    for (final p in [...state.pinnedPosts, ...state.posts]) {
      if (p.id == postId) return p;
    }
    return null;
  }

  void _replacePost(FeedPostEntity post) {
    var changed = false;
    List<FeedPostEntity> pinned = state.pinnedPosts;
    List<FeedPostEntity> regular = state.posts;

    final pIndex = pinned.indexWhere((p) => p.id == post.id);
    if (pIndex >= 0) {
      pinned = [...pinned]..[pIndex] = post;
      changed = true;
    }

    final rIndex = regular.indexWhere((p) => p.id == post.id);
    if (rIndex >= 0) {
      regular = [...regular]..[rIndex] = post;
      changed = true;
    }

    if (changed) {
      emit(state.copyWith(pinnedPosts: pinned, posts: regular));
    }
  }
}
