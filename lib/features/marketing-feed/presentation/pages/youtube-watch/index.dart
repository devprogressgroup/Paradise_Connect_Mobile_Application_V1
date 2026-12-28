import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_badge.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_external_link.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_share.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_state.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_author_badges.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_comment_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_post_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_player.dart';

/// Buka halaman tonton video YouTube (gaya halaman video YouTube)d: pemutar di atas, lalu judul,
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
  void _openAuthorProfile(FeedPostEntity post) {
    final author = post.author;
    if (author.id > 0 && !author.isOfficial) {
      context.pushNamed(
        'marketingFeedProfile',
        queryParameters: {'user_id': '${author.id}'},
      );
    }
  }

  /// Bottom sheet detail pembuat: foto, nama, jabatan, info tayang, lalu aksi lihat profil / tonton di YouTube.
  void _showAuthorDetail(FeedPostEntity post) {
    final author = post.author;
    final link = post.link!;
    final channel = (link.channel ?? '').trim();
    final canOpenProfile = author.id > 0 && !author.isOfficial;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              FeedAvatar(
                name: author.name,
                initials: author.initials,
                photoUrl: author.photoUrl,
                isModerator: author.isModerator,
                size: 72,
                showWinnerBadge: kShowWinnerBadges && author.isActiveWinner,
              ),
              const SizedBox(height: 12),
              Text(
                author.name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              FeedAuthorBadgeRow(
                badge: author.badge,
                showWinner: author.isActiveWinner,
                onWinnerTap: () => showFeedWinnerSheet(context, author),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _detailRow(Icons.schedule_rounded, 'Tayang', DateHelper.timeAgo(post.publishAt)),
              if (channel.isNotEmpty) _detailRow(Icons.smart_display_rounded, 'Kanal', channel),
              _detailRow(Icons.play_circle_outline_rounded, 'Sumber', 'YouTube'),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (canOpenProfile)
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.person_rounded, size: 18),
                        label: const Text('Lihat profil'),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _openAuthorProfile(post);
                        },
                      ),
                    ),
                  if (canOpenProfile) const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Tonton di YouTube'),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        openExternalFeedLink(context, link.url);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(grey2Color)),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 13, color: Color(grey2Color))),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketingFeedCubit, MarketingFeedState>(
      builder: (context, state) => _buildPage(context, _livePost(state)),
    );
  }

  /// Panel info di bawah video: nama author (ditap ke profil), tombol Detail, judul, dan kanal.
  Widget _buildInfoPanel(FeedPostEntity post, FeedLinkEntity link, String channel) {
    final author = post.author;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openAuthorProfile(post),
                child: Row(
                  children: [
                    FeedAvatar(
                      name: author.name,
                      initials: author.initials,
                      photoUrl: author.photoUrl,
                      isModerator: author.isModerator,
                      size: 36,
                      showWinnerBadge: kShowWinnerBadges && author.isActiveWinner,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        author.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () => _showAuthorDetail(post),
              icon: const Icon(Icons.info_outline_rounded, size: 18),
              label: const Text('Detail'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(whiteColor),
                foregroundColor: Colors.black87,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          link.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3),
        ),
        if (channel.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            channel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
        const SizedBox(height: 10),
        // Footer memakai ikon dan teks putih di latar hitam (warna tema terang tidak terlihat di sini).
        IconTheme(
          data: const IconThemeData(color: Colors.white),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: FeedPostFooter(
              post: post,
              onReact: (r) => _react(post, r),
              onComment: () => _openComments(post),
              onShare: (origin) => FeedShare.sharePost(context, post, origin: origin),
              showCounts: post.status == FeedPostStatus.published,
            ),
          ),
        ),
      ],
    );
  }

  /// Satu tema untuk semua video (Shorts dan biasa): latar hitam, bar atas, pemutar, lalu panel info.
  /// Shorts: pemutar mengisi sisa layar, panel di bawah. Video biasa: 16:9 penuh lebar, deskripsi bisa di-scroll.
  Widget _buildPage(BuildContext context, FeedPostEntity post) {
    final link = post.link!;
    final channel = (link.channel ?? '').trim();
    final description = (link.description ?? '').trim();
    final isShort = link.url.contains('/shorts/');
    final player = FeedYoutubePlayer(
      videoId: widget.videoId,
      visible: true,
      poster: const ColoredBox(color: Colors.black),
    );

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
                if (!kIsWeb)
                  IconButton(
                    tooltip: 'Layar penuh',
                    icon: const Icon(Icons.fullscreen_rounded, color: Colors.white),
                    onPressed: () => openFeedYoutubeFullscreen(context, widget.videoId),
                  ),
                IconButton(
                  tooltip: 'Buka di YouTube',
                  icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                  onPressed: () => openExternalFeedLink(context, link.url),
                ),
              ],
            ),
            if (isShort) ...[
              Expanded(child: player),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: _buildInfoPanel(post, link, channel),
              ),
            ] else ...[
              AspectRatio(aspectRatio: 16 / 9, child: player),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoPanel(post, link, channel),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () =>
                              setState(() => _descriptionExpanded = !_descriptionExpanded),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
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
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _descriptionExpanded
                                      ? 'Tampilkan lebih sedikit'
                                      : 'Selengkapnya',
                                  style: const TextStyle(
                                    color: Colors.white,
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
              ),
            ],
          ],
        ),
      ),
    );
  }
}
