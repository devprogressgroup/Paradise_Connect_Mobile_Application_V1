import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_share.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_state.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_comment_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_fullscreen.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_view.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_post_card.dart';

/// Buka halaman play video (gaya halaman YouTube) untuk video yang diunggah ke kiriman.
void openFeedVideoWatch(
  BuildContext context, {
  required FeedPostEntity post,
  required FeedMediaEntity media,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FeedVideoWatchPage(post: post, media: media),
    ),
  );
}

/// Halaman play video: latar hitam, pemutar di atas (rasio video asli, default 16:9),
/// lalu author, teks kiriman, dan aksi like/komentar/bagikan. Sama temanya dengan halaman YouTube.
class FeedVideoWatchPage extends StatefulWidget {
  final FeedPostEntity post;
  final FeedMediaEntity media;

  const FeedVideoWatchPage({super.key, required this.post, required this.media});

  @override
  State<FeedVideoWatchPage> createState() => _FeedVideoWatchPageState();
}

class _FeedVideoWatchPageState extends State<FeedVideoWatchPage> {
  /// Viewer layar penuh sedang terbuka: pemutar di halaman di-pause supaya tidak ada dua suara.
  bool _inFullscreen = false;

  FeedPostEntity get post => widget.post;
  FeedMediaEntity get media => widget.media;

  FeedPostEntity _livePost(MarketingFeedState state) {
    for (final p in [...state.pinnedPosts, ...state.posts]) {
      if (p.id == post.id) return p;
    }
    return post;
  }

  /// Rasio dari ukuran video asli kalau ada; selain itu 16:9.
  double get _ratio {
    final w = media.width ?? 0;
    final h = media.height ?? 0;
    return (w > 0 && h > 0) ? w / h : 16 / 9;
  }

  Future<void> _openFullscreen() async {
    setState(() => _inFullscreen = true);
    await openFeedMediaFullscreen(context, media: [media]);
    if (mounted) setState(() => _inFullscreen = false);
  }

  Future<void> _react(BuildContext context, FeedPostEntity p, FeedReaction reaction) async {
    final error = await context.read<MarketingFeedCubit>().react(p.id, reaction);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _openComments(BuildContext context, FeedPostEntity p) async {
    final cubit = context.read<MarketingFeedCubit>();
    await showFeedCommentSheet(context, p);
    cubit.reloadPost(p.id);
  }

  void _openProfile(BuildContext context, FeedPostEntity p) {
    final author = p.author;
    if (author.id > 0 && !author.isOfficial) {
      context.pushNamed(
        'marketingFeedProfile',
        queryParameters: {'user_id': '${author.id}'},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketingFeedCubit, MarketingFeedState>(
      builder: (context, state) => _buildPage(context, _livePost(state)),
    );
  }

  Widget _buildPage(BuildContext context, FeedPostEntity p) {
    final author = p.author;
    final text = (p.text).trim();
    final url = media.url;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Layar penuh',
                  icon: const Icon(Icons.fullscreen_rounded, color: Colors.white),
                  onPressed: url == null || url.isEmpty ? null : _openFullscreen,
                ),
              ],
            ),
            AspectRatio(
              aspectRatio: _ratio,
              child: (url == null || url.isEmpty)
                  ? const ColoredBox(color: Colors.black)
                  : FeedVideoPlayer(url: url, autoPlay: true, active: !_inFullscreen, showProgressBar: true),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openProfile(context, p),
                      child: Row(
                        children: [
                          FeedAvatar(
                            name: author.name,
                            initials: author.initials,
                            photoUrl: author.photoUrl,
                            isModerator: author.isModerator,
                            size: 36,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  author.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  DateHelper.timeAgo(p.publishAt),
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (text.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        text,
                        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Footer memakai ikon dan teks putih di latar hitam.
                    IconTheme(
                      data: const IconThemeData(color: Colors.white),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(color: Colors.white),
                        child: FeedPostFooter(
                          post: p,
                          onReact: (r) => _react(context, p, r),
                          onComment: () => _openComments(context, p),
                          onShare: (origin) =>
                              FeedShare.sharePost(context, p, origin: origin),
                          showCounts: p.status == FeedPostStatus.published,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
