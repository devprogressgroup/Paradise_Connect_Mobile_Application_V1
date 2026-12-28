import 'package:flutter/material.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_cached_image.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_skeleton.dart';

/// Thumbnail YouTube 16:9 tanpa bar hitam. Coba `maxresdefault` dulu, lalu `mqdefault` (16:9 juga) kalau gagal.
/// Tidak memakai `hqdefault` karena itu 4:3 dengan bar hitam di atas dan bawah.
/// [fallback] dipakai kalau kedua URL gagal.
class FeedYoutubeThumb extends StatelessWidget {
  final String videoId;
  final Widget fallback;
  /// Lebar decode (piksel). Dipakai di grid agar thumbnail 1280 px tidak di-decode penuh per tile.
  final int? decodeWidth;

  const FeedYoutubeThumb({
    super.key,
    required this.videoId,
    required this.fallback,
    this.decodeWidth,
  });

  @override
  Widget build(BuildContext context) {
    final high = 'https://i.ytimg.com/vi/$videoId/maxresdefault.jpg';
    final medium = 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';
    return FeedCachedImage(
      url: high,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      decodeWidth: decodeWidth,
      placeholder: const FeedMediaSkeleton(isVideo: true),
      errorWidget: FeedCachedImage(
        url: medium,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        decodeWidth: decodeWidth,
        placeholder: const FeedMediaSkeleton(isVideo: true),
        errorWidget: fallback,
      ),
    );
  }
}
