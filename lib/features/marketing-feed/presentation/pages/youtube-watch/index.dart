import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_external_link.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_share.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_state.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_comment_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_post_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_player.dart';

/// Buka halaman tonton video YouTube (gaya halaman video YouTube): pemutar di atas, lalu judul,
/// nama kanal, like/dislike/komentar, dan deskripsi. Dibuka dari thumbnail kiriman di feed.
void openFeedYoutubeWatch(
  BuildContext context, {
  required FeedPostEntity post,
  required String videoId,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => FeedYoutubeWatchPage(post: post, videoId: videoId),
    ),
  );
}

class FeedYoutubeWatchPage extends StatefulWidget {
  final FeedPostEntity post;
  final String videoId;

  const FeedYoutubeWatchPage({
    super.key,
    required this.post,
    required this.videoId,
  });

  @override
  State<FeedYoutubeWatchPage> createState() => _FeedYoutubeWatchPageState();
}

class _FeedYoutubeWatchPageState extends State<FeedYoutubeWatchPage> {
  bool _descriptionExpanded = false;

  /// Versi kiriman terbaru dari cubit (like, dislike, komentar ikut berubah); kalau tidak ada, pakai versi awal.
  FeedPostEntity _livePost(MarketingFeedState state) {
    final id = widget.post.id;
    for (final p in [...state.pinnedPosts, ...state.posts]) {
      if (p.id == id) return p;
    }
    return widget.post;
  }

  Future<void> _react(FeedPostEntity post, FeedReaction reaction) async {
    final error = await context.read<MarketingFeedCubit>().react(post.id, reaction);
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _openComments(FeedPostEntity post) async {
    final cubit = context.read<MarketingFeedCubit>();
    await showFeedCommentSheet(context, post);
    cubit.reloadPost(post.id);
  }

  /// Pembuat kiriman: foto/inisial, nama (membuka profil seperti di feed), dan waktu tayang.
  Widget _buildAuthor(FeedPostEntity post) {
    final author = post.author;
    void openProfile() {
      if (author.id > 0 && !author.isOfficial) {
        context.pushNamed(
          'marketingFeedProfile',
          queryParameters: {'user_id': '${author.id}'},
        );
      }
    }

    return Row(
      children: [
        GestureDetector(
          onTap: openProfile,
          child: FeedAvatar(
            name: author.name,
            initials: author.initials,
            photoUrl: author.photoUrl,
            isModerator: author.isModerator,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: openProfile,
                child: Text(
                  author.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                DateHelper.timeAgo(post.publishAt),
                style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketingFeedCubit, MarketingFeedState>(
      builder: (context, state) => _buildPage(context, _livePost(state)),
    );
  }

  Widget _buildPage(BuildContext context, FeedPostEntity post) {
    final link = post.link!;
    final channel = (link.channel ?? '').trim();
    final description = (link.description ?? '').trim();
    final initial = channel.isEmpty ? 'Y' : channel[0].toUpperCase();

    return Scaffold(
      backgroundColor: const Color(whiteColor),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Buka di YouTube',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => openExternalFeedLink(context, link.url),
                ),
              ],
            ),
            AspectRatio(
              aspectRatio: 16 / 9,
              child: FeedYoutubePlayer(
                videoId: widget.videoId,
                visible: true,
                poster: const ColoredBox(color: Colors.black),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _buildAuthor(post),
                  const SizedBox(height: 14),
                  Text(
                    link.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(primaryColor),
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: Color(whiteColor),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          channel.isEmpty ? 'YouTube' : channel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => openExternalFeedLink(context, link.url),
                        icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                        label: const Text('YouTube'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FeedPostFooter(
                    post: post,
                    onReact: (r) => _react(post, r),
                    onComment: () => _openComments(post),
                    onShare: (origin) =>
                        FeedShare.sharePost(context, post, origin: origin),
                    showCounts: post.status == FeedPostStatus.published,
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setState(() => _descriptionExpanded = !_descriptionExpanded),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(grey9Color),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              description,
                              maxLines: _descriptionExpanded ? null : 3,
                              overflow: _descriptionExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _descriptionExpanded ? 'Tampilkan lebih sedikit' : 'Selengkapnya',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
