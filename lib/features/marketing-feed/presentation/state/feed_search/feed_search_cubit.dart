import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_list_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/search_feed_people_usecase.dart';
import 'package:progress_group/features/marketing-feed/domain/usecases/search_feed_posts_usecase.dart';

enum FeedSearchStatus { initial, loading, loaded, error }

class FeedSearchState {
  final FeedSearchStatus status;
  final String query;
  final FeedSearchTab tab;
  final List<FeedPostEntity> items;
  /// Kartu Wall of Fame yang cocok dengan kata kunci (tab Semua saja).
  final List<FameListCardEntity> fame;
  /// Orang yang cocok (tab Semua dan tab Orang).
  final List<FeedSearchPersonEntity> people;
  final String? errorMessage;

  const FeedSearchState({
    this.status = FeedSearchStatus.initial,
    this.query = '',
    this.tab = FeedSearchTab.all,
    this.items = const [],
    this.fame = const [],
    this.people = const [],
    this.errorMessage,
  });

  /// Hasil kosong untuk tab aktif (dipakai saat kata kunci kosong atau tab berganti).
  bool get isEmptyResult => tab == FeedSearchTab.people
      ? people.isEmpty
      : items.isEmpty && fame.isEmpty && people.isEmpty;
}

/// State halaman pencarian Marketing Feed. Tab: Semua, Postingan, Orang.
class FeedSearchCubit extends Cubit<FeedSearchState> {
  final SearchFeedPostsUseCase searchFeedPostsUseCase;
  final SearchFeedPeopleUseCase searchFeedPeopleUseCase;

  /// Nomor permintaan terakhir. Respons dari permintaan lama (mis. tab sudah berganti) dibuang.
  int _requestSeq = 0;

  FeedSearchCubit({
    required this.searchFeedPostsUseCase,
    required this.searchFeedPeopleUseCase,
  }) : super(const FeedSearchState());

  /// [tab] kosong = pakai tab yang sedang aktif.
  Future<void> search(String q, {FeedSearchTab? tab}) async {
    final query = q.trim();
    final activeTab = tab ?? state.tab;
    if (query.isEmpty) {
      // Batalkan request yang masih berjalan supaya hasilnya tidak muncul lagi.
      _requestSeq++;
      emit(FeedSearchState(tab: activeTab));
      return;
    }
    final seq = ++_requestSeq;
    emit(FeedSearchState(status: FeedSearchStatus.loading, query: query, tab: activeTab));

    if (activeTab == FeedSearchTab.people) {
      final result = await searchFeedPeopleUseCase(q: query);
      if (isClosed || seq != _requestSeq) return;
      result.fold(
        (message) => _emitError(query, activeTab, message),
        (page) => emit(
          FeedSearchState(
            status: FeedSearchStatus.loaded,
            query: query,
            tab: activeTab,
            people: page.items,
          ),
        ),
      );
      return;
    }

    final result = await searchFeedPostsUseCase(q: query, tab: activeTab.wire);
    if (isClosed || seq != _requestSeq) return;
    result.fold(
      (message) => _emitError(query, activeTab, message),
      (page) => emit(
        FeedSearchState(
          status: FeedSearchStatus.loaded,
          query: query,
          tab: activeTab,
          items: page.items,
          fame: page.fame,
          people: page.people,
        ),
      ),
    );
  }

  /// Ganti tab. Kalau kata kunci sudah ada, hasil dimuat ulang untuk tab baru.
  Future<void> selectTab(FeedSearchTab tab) async {
    if (tab == state.tab) return;
    if (state.query.isEmpty) {
      emit(FeedSearchState(tab: tab));
      return;
    }
    await search(state.query, tab: tab);
  }

  void _emitError(String query, FeedSearchTab tab, String message) => emit(
    FeedSearchState(
      status: FeedSearchStatus.error,
      query: query,
      tab: tab,
      errorMessage: message,
    ),
  );
}
