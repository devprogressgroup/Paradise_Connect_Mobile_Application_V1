import 'package:dartz/dartz.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_search_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/repositories/marketing_feed_repository.dart';

/// Cari orang (tab "Orang") yang punya kiriman yang boleh dilihat user.
class SearchFeedPeopleUseCase {
  final MarketingFeedRepository repository;

  SearchFeedPeopleUseCase(this.repository);

  Future<Either<String, FeedSearchPeoplePageEntity>> call({
    required String q,
    int page = 1,
    int perPage = 20,
  }) async {
    return await repository.searchFeedPeople(q: q, page: page, perPage: perPage);
  }
}
