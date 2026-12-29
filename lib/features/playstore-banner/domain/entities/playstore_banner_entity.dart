import 'package:equatable/equatable.dart';

/// Banner Play Store / profile di menu Home. Sumber: GET /api/playstore-banner (backend).
/// Server menghitung setiap tampilan (maks. [maxViews] per user), jadi aplikasi cukup memanggil sekali per sesi.
class PlaystoreBannerEntity extends Equatable {
  final bool show;

  /// 'open_playstore' | 'open_profile' | null (kalau show = false).
  final String? action;
  final int viewCount;
  final int maxViews;

  /// URL gambar popup (dari server). Null kalau show = false.
  final String? imageUrl;

  /// URL Play Store (dari server), hanya terisi untuk action 'open_playstore'.
  final String? playstoreUrl;

  const PlaystoreBannerEntity({
    required this.show,
    required this.action,
    required this.viewCount,
    required this.maxViews,
    this.imageUrl,
    this.playstoreUrl,
  });

  bool get opensPlaystore => action == 'open_playstore';
  bool get opensProfile => action == 'open_profile';

  static const hidden = PlaystoreBannerEntity(show: false, action: null, viewCount: 0, maxViews: 10);

  @override
  List<Object?> get props => [show, action, viewCount, maxViews, imageUrl, playstoreUrl];
}
