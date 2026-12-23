import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';
import 'package:video_player/video_player.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_program_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_cached_image.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_skeleton.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_view.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_player.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_thumb.dart';

/// Tile kotak untuk tampilan grid (gaya Explore Instagram): thumbnail media pertama, ikon video/galeri
/// di pojok, atau cuplikan teks kalau kiriman tidak punya media.
class FeedPostGridTile extends StatelessWidget {
  final FeedPostEntity post;
  final VoidCallback onTap;

  const FeedPostGridTile({super.key, required this.post, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final media = post.media.isNotEmpty ? post.media.first : post.poll?.image;
    final mediaCount = post.media.length;
    final link = post.link;
    final youtubeId = link != null && link.isYoutube ? youtubeVideoIdFromUrl(link.url) : null;

    final Widget content;
    if (youtubeId != null) {
      content = FeedYoutubeThumb(videoId: youtubeId, fallback: _textTile(post), decodeWidth: 300);
    } else if (media != null && (media.url ?? '').isNotEmpty && !media.isVideo) {
      // Pakai thumbnail kecil dari backend; kalau belum ada, pakai URL asli.
      final thumb = media.thumbUrl ?? '';
      content = FeedCachedImage(
        url: thumb.isNotEmpty ? thumb : media.url!,
        decodeWidth: 300,
        placeholder: const FeedMediaSkeleton(),
        revisitPlaceholder: const FeedMediaStillPlaceholder(),
        errorWidget: _textTile(post),
      );
    } else if (media != null && media.isVideo) {
      // Video: pakai thumbnail dari backend kalau ada. Kalau tidak, tampilkan frame pertama video.
      final thumb = media.thumbUrl ?? '';
      final url = media.url ?? '';
      if (thumb.isNotEmpty) {
        content = FeedCachedImage(
          url: thumb,
          decodeWidth: 300,
          placeholder: const FeedMediaSkeleton(),
          revisitPlaceholder: const FeedMediaStillPlaceholder(),
          errorWidget: _videoTile(),
        );
      } else if (url.isNotEmpty) {
        content = OnScreenBuilder(
          builder: (context, visible) => FeedVideoFrameThumb(
            url: url,
            visible: visible,
            placeholder: const FeedMediaSkeleton(isVideo: true),
            fallback: _videoTile(),
          ),
        );
      } else {
        content = _videoTile();
      }
    } else {
      content = _textTile(post);
    }

    return _GridTileFrame(
      onTap: onTap,
      content: content,
      badge: _badgeFor(media?.isVideo ?? false, mediaCount, youtubeId != null),
      restricted: post.audienceType != FeedAudienceType.all,
    );
  }

  IconData? _badgeFor(bool isVideo, int mediaCount, bool isYoutube) {
    if (isYoutube || isVideo) return Icons.play_arrow_rounded;
    if (mediaCount > 1) return Icons.collections_rounded;
    return null;
  }

  Widget _videoTile() {
    return const ColoredBox(
      color: Color(grey10Color),
      child: Center(
        child: Icon(Icons.play_circle_outline_rounded, size: 32, color: Colors.white70),
      ),
    );
  }

  Widget _textTile(FeedPostEntity post) {
    final text = post.text.trim().isNotEmpty
        ? post.text.trim()
        : (post.link?.title ?? post.label ?? '');
    return ColoredBox(
      color: const Color(background2Color),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          text,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.3),
        ),
      ),
    );
  }
}

/// Tile Wall of Fame di grid: poster media, atau piala kalau belum ada media.
class FeedFameGridTile extends StatelessWidget {
  final FameEntryEntity fame;
  final VoidCallback onTap;

  const FeedFameGridTile({super.key, required this.fame, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isVideo = fame.mediaType == 'video';
    // Placeholder piala untuk semua poster gambar. Poster tidak diunduh di grid, karena thumbnail dari
    // backend masih berukuran file asli (±11 MB) dan membuat memori penuh.
    final trophy = const ColoredBox(
      color: Color(background2Color),
      child: Center(
        child: Icon(Icons.emoji_events, size: 32, color: Color(orangeAccentColor)),
      ),
    );

    final url = fame.mediaUrl ?? '';
    final Widget content;
    if (isVideo && url.isNotEmpty) {
      // Video tidak punya thumbnail dari backend, jadi frame pertamanya ditampilkan langsung.
      content = OnScreenBuilder(
        builder: (context, visible) => FeedVideoFrameThumb(
          url: url,
          visible: visible,
          placeholder: const FeedMediaSkeleton(isVideo: true),
          fallback: trophy,
        ),
      );
    } else {
      // Gambar memakai thumbnail kecil dari backend. Tanpa thumbnail, piala (jangan pakai URL asli: ±11 MB).
      final thumb = fame.mediaThumbUrl ?? '';
      content = thumb.isEmpty
          ? trophy
          : FeedCachedImage(
              url: thumb,
              decodeWidth: 300,
              placeholder: const FeedMediaSkeleton(),
              revisitPlaceholder: const FeedMediaStillPlaceholder(),
              errorWidget: trophy,
            );
    }

    return _GridTileFrame(
      onTap: onTap,
      content: content,
      badge: fame.winners.length > 1 ? Icons.groups_rounded : Icons.emoji_events_rounded,
    );
  }
}

/// Frame pertama video untuk tile grid (fame dan post tanpa thumbnail). Controller baru dibuat saat tile pertama kali terlihat,
/// lalu di-seek ke 0 supaya frame pertama tampil (paused, muted). Tidak diputar.
class FeedVideoFrameThumb extends StatefulWidget {
  final String url;
  final bool visible;
  final Widget placeholder;
  final Widget fallback;

  const FeedVideoFrameThumb({
    required this.url,
    required this.visible,
    required this.placeholder,
    required this.fallback,
  });

  @override
  State<FeedVideoFrameThumb> createState() => FeedVideoFrameThumbState();
}

class FeedVideoFrameThumbState extends State<FeedVideoFrameThumb> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.visible) _init();
  }

  @override
  void didUpdateWidget(covariant FeedVideoFrameThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller == null && widget.visible) _init();
  }

  /// Header Authorization hanya untuk URL yang belum bertanda tangan (sama seperti FeedVideoPlayer).
  Map<String, String> _headersFor(String url) {
    final signed = Uri.parse(url).queryParameters.keys.any((k) {
      final key = k.toLowerCase();
      return key.contains('signature') || key == 'sig' || key.startsWith('x-amz-');
    });
    return signed ? const {} : AuthTokenCache.getAuthHeadersFor(url);
  }

  Future<void> _init() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
      httpHeaders: _headersFor(widget.url),
    );
    _controller = controller;
    try {
      // Batas waktu supaya video yang tidak pernah siap berakhir di fallback, bukan skeleton selamanya.
      await controller.initialize().timeout(const Duration(seconds: 12));
      debugPrint('FameVideoFrame siap ${widget.url} size=${controller.value.size}');
      await controller.setVolume(0);
      // Beberapa platform tidak mengirim frame untuk video yang hanya di-seek saat paused.
      // Diputar sebentar lalu di-pause supaya frame pertama ter-render.
      await controller.play();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await controller.pause();
      await controller.seekTo(Duration.zero);
      debugPrint('FameVideoFrame frame siap ${widget.url} size=${controller.value.size}');
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (error) {
      debugPrint('FameVideoFrame gagal memuat ${widget.url}: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.fallback;
    final controller = _controller;
    if (!_ready || controller == null) return widget.placeholder;
    // Ukuran video kadang belum terbaca (0). Pakai 16:9 supaya texture tetap punya area gambar.
    final rawSize = controller.value.size;
    final hasSize = rawSize.width > 0 && rawSize.height > 0;
    final width = hasSize ? rawSize.width : 16.0;
    final height = hasSize ? rawSize.height : 9.0;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: width,
          height: height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

class _GridTileFrame extends StatelessWidget {
  final VoidCallback onTap;
  final Widget content;
  final IconData? badge;

  /// Kiriman untuk audience terbatas: border warna di dalam tile (penanda bukan untuk semua orang).
  final bool restricted;

  const _GridTileFrame({
    required this.onTap,
    required this.content,
    this.badge,
    this.restricted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          if (restricted)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(primaryColor), width: 2),
                ),
              ),
            ),
          if (badge != null)
            Positioned(
              top: 4,
              right: 4,
              child: Icon(badge, size: 16, color: Colors.white),
            ),
        ],
      ),
    );
  }
}
