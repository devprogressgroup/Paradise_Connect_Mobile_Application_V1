import 'package:dartz/dartz.dart';
import 'package:progress_group/core/network/marketing_feed_exception.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/repositories/marketing_feed_repository.dart';

/// Akses ke endpoint izin dan pilihan audience untuk widget (picker composer dan form kartu).
/// Dipasang sekali dari main.dart, sama seperti [FeedLiveStats]. Semua hasil dikembalikan apa adanya:
/// error dari server ditampilkan, tidak diganti data cadangan.
class FeedAudienceLookup {
  FeedAudienceLookup._();

  static final FeedAudienceLookup instance = FeedAudienceLookup._();

  MarketingFeedRepository? _repo;

  void attach(MarketingFeedRepository repo) => _repo = repo;

  MarketingFeedRepository get _r {
    final repo = _repo;
    if (repo == null) {
      throw StateError('FeedAudienceLookup belum di-attach di main.dart');
    }
    return repo;
  }

  Future<Either<MarketingFeedException, FeedAbilities>> abilities() =>
      _r.getAbilities();

  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> townships() =>
      _r.getAudienceTownships();

  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> teams({
    int? townshipId,
  }) => _r.getAudienceTeams(townshipId: townshipId);

  Future<Either<MarketingFeedException, List<FeedAudienceTreeNode>>> subtreeRoots({
    int? townshipId,
  }) => _r.getAudienceSubtreeRoots(townshipId: townshipId);

  /// [postedAs] = true untuk dropdown posting atas nama (hanya user ber-PostAsMe).
  Future<Either<MarketingFeedException, List<FeedAudienceOption>>> users({
    int? townshipId,
    String? q,
    bool postedAs = false,
  }) => _r.getAudienceUsers(townshipId: townshipId, q: q, postedAs: postedAs);
}
