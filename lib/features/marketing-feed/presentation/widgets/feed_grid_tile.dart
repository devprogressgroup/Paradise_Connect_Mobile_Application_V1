import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_program_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_cached_image.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_skeleton.dart';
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
      content = FeedCachedImage(
        url: media.url!,
        decodeWidth: 300,
        placeholder: const FeedMediaSkeleton(),
        revisitPlaceholder: const FeedMediaStillPlaceholder(),
        errorWidget: _textTile(post),
      );
    } else if (media != null && media.isVideo) {
      content = _videoTile();
    } else {
      content = _textTile(post);
    }

    return _GridTileFrame(
      onTap: onTap,
      content: content,
      badge: _badgeFor(media?.isVideo ?? false, mediaCount, youtubeId != null),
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
    final url = fame.mediaUrl ?? '';
    final isVideo = fame.mediaType == 'video';
    final trophy = const ColoredBox(
      color: Color(background2Color),
      child: Center(
        child: Icon(Icons.emoji_events, size: 32, color: Color(orangeAccentColor)),
      ),
    );

    final Widget content;
    if (url.isEmpty) {
      content = trophy;
    } else if (isVideo) {
      content = const ColoredBox(
        color: Color(grey10Color),
        child: Center(
          child: Icon(Icons.play_circle_outline_rounded, size: 32, color: Colors.white70),
        ),
      );
    } else {
      content = FeedCachedImage(
        url: (fame.mediaThumbUrl ?? '').isNotEmpty ? fame.mediaThumbUrl! : url,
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

class _GridTileFrame extends StatelessWidget {
  final VoidCallback onTap;
  final Widget content;
  final IconData? badge;

  const _GridTileFrame({required this.onTap, required this.content, this.badge});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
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
