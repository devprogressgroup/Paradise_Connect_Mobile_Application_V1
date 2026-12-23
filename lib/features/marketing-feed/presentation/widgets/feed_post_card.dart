import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/core/utils/helpers/initial_name_helper.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_author_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_stats_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_live/feed_live_stats.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_external_link.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_manage_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_formatted_text_controller.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_link_default_thumb.dart';
import 'package:progress_group/features/marketing-feed/presentation/pages/youtube-watch/index.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_media_view.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_player.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_poll_box.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_report_button.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_author_badges.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_youtube_thumb.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_badge.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_section.dart';

/// Posisi global sebuah widget (untuk sharePositionOrigin). Null kalau belum dirender.
Rect? _rectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Kartu satu item feed — post biasa, poll, atau link sosmed. Kiriman sendiri yang masih
/// direview/ditolak tampil dengan bingkai oranye & tanpa tombol interaksi.
class FeedPostCard extends StatelessWidget {
  final FeedPostEntity post;
  final ValueChanged<FeedReaction>? onReact;
  final VoidCallback? onComment;
  final void Function(Rect? origin)? onShare;
  final Future<String?> Function(List<int> optionIndexes)? onVote;

  /// Widget tambahan di dalam kartu, di bawah isi (dipakai untuk tombol moderasi).
  final Widget? footer;

  /// false = nama/avatar pembuat tidak membuka profil (dipakai di halaman profil itu sendiri).
  final bool linkAuthorProfile;

  /// true = menu titik tiga di kanan atas (berisi Laporkan). Dipakai di Home untuk kiriman tayang milik orang lain.
  final bool canReport;

  /// Aksi kiriman di menu titik tiga kanan atas (mis. aksi draft di Detail Post). Null atau kosong = tidak ada menu.
  /// Dipakai dengan [canReport] tidak bersamaan: kalau ada menu, menu ini yang tampil.
  final List<FeedCardAction>? menu;

  /// true = hitungan dan komentar terbaru diperbarui lewat polling ([FeedLiveStats]) selama kartu di layar.
  /// Dipakai di Home dan profil. false = kartu dasar tanpa polling (dipakai di dalam kartu itu sendiri).
  final bool liveUpdates;

  /// true = tag "Menunggu tinjauan" / "Ditolak moderator" (dengan alasan) tampil di bawah isi, bukan di atas.
  /// Dipakai di halaman detail. false = di atas (default).
  final bool pendingTagAtBottom;

  const FeedPostCard({
    super.key,
    required this.post,
    this.onReact,
    this.onComment,
    this.onShare,
    this.onVote,
    this.footer,
    this.linkAuthorProfile = true,
    this.liveUpdates = true,
    this.canReport = false,
    this.menu,
    this.pendingTagAtBottom = false,
  });

  bool get _isPending =>
      post.status == FeedPostStatus.review ||
      post.status == FeedPostStatus.rejected;

  BoxDecoration get _decoration => _isPending
      ? BoxDecoration(
          color: const Color(whiteColor),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Color(
              post.status == FeedPostStatus.rejected
                  ? redAccentColor
                  : orangeAccentColor,
            ).withValues(alpha: 0.45),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(shadowColor).withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        )
      : _audienceBorder(feedCardDecoration());

  /// Kiriman untuk audience terbatas (bukan Semua) diberi border warna sebagai penanda bukan untuk semua orang.
  BoxDecoration _audienceBorder(BoxDecoration base) {
    if (post.audienceType == FeedAudienceType.all) return base;
    return BoxDecoration(
      color: base.color,
      borderRadius: base.borderRadius,
      boxShadow: base.boxShadow,
      border: Border.all(color: const Color(primaryColor), width: 1.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!liveUpdates) return _withPin(_buildCard(context));
    return FeedLiveWatch(
      postId: post.id,
      child: ValueListenableBuilder<FeedStatsEntity?>(
        valueListenable: FeedLiveStats.instance.of(post.id),
        builder: (context, live, _) {
          return FeedPostCard(
            post: live == null ? post : _withLive(post, live),
            onReact: onReact,
            onComment: onComment,
            onShare: onShare,
            onVote: onVote,
            footer: footer,
            linkAuthorProfile: linkAuthorProfile,
            liveUpdates: false,
            canReport: canReport,
            menu: menu,
            pendingTagAtBottom: pendingTagAtBottom,
          );
        },
      ),
    );
  }

  /// Hitungan, poll, dan komentar terbaru dari polling menggantikan nilai saat kartu ini dibuat.
  FeedPostEntity _withLive(FeedPostEntity p, FeedStatsEntity s) {
    final c = s.latestComments.isEmpty ? null : s.latestComments.first;
    return p.copyWith(
      likeCount: s.likes,
      dislikeCount: s.dislikes,
      commentCount: s.comments,
      poll: _livePoll(p.poll, s.poll),
      latestComment: c == null
          ? null
          : FeedCommentEntity(
              id: c.id,
              author: FeedAuthorEntity(
                id: 0,
                name: c.authorName,
                initials: getInitials(c.authorName),
              ),
              text: c.body,
              createdAt: c.createdAt,
            ),
    );
  }

  /// Suara per opsi, total pemilih, dan status vote dari polling. Label dan gambar tetap dari poll awal.
  FeedPollEntity? _livePoll(FeedPollEntity? base, FeedPollStatsEntity? live) {
    if (base == null || live == null) return base;
    final counts = {for (final o in live.options) o.index: o};
    return FeedPollEntity(
      options: [
        for (final o in base.options)
          FeedPollOptionEntity(
            index: o.index,
            label: o.label,
            votes: counts[o.index]?.votes ?? o.votes,
            percent: counts[o.index]?.percent ?? o.percent,
          ),
      ],
      totalVoters: live.totalVoters,
      isMultiple: base.isMultiple,
      image: base.image,
      myVotes: live.myVotes,
      hasVoted: live.hasVoted,
    );
  }

  /// Ikon pin selalu di pojok kanan atas kartu, untuk semua jenis kiriman yang disematkan.
  /// Kalau ada menu titik tiga, pin digeser ke kiri menu supaya tidak tertutup.
  Widget _withPin(Widget card) {
    if (!post.isPinned) return card;
    return Stack(
      children: [
        card,
        Positioned(
          top: 12,
          right: canReport || (menu?.isNotEmpty ?? false) ? 44 : 12,
          child: const Icon(Icons.push_pin, size: 16, color: Color(primaryColor)),
        ),
      ],
    );
  }

  Widget _buildCard(BuildContext context) {
    if (post.type == FeedPostType.link) return _buildLinkCard(context);

    // Di daftar persetujuan (footer khusus) ikon tetap tampil, supaya terlihat izin yang diberikan pembuat.
    final showFooter =
        post.status == FeedPostStatus.published || footer != null || menu != null;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: _decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isPending && !pendingTagAtBottom) ...[
                  _buildPendingTag(),
                  const SizedBox(height: 10),
                ],
                _buildHeader(context),
              ],
            ),
          ),
          // Urutan kiriman: media dulu, baru caption/teks dan poll.
          if (post.type == FeedPostType.post && post.media.isNotEmpty)
            FeedMediaCarousel(media: post.media, post: post),
          if (post.type == FeedPostType.poll && post.media.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
              child: FeedMediaCarousel(media: post.media, post: post),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.text.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  FeedRichText(
                    post.text,
                    trailing: post.poll?.isMultiple == true
                        ? ' (boleh pilih lebih dari 1)'
                        : null,
                  ),
                ],
                if (post.type == FeedPostType.poll && post.poll != null) ...[
                  const SizedBox(height: 10),
                  // Satu media tampil di dalam kotak poll. Galeri (lebih dari satu) tampil di atas caption.
                  FeedPollBox(
                    poll: post.poll!,
                    image: post.media.length == 1 ? post.media.first : null,
                    onVote: onVote,
                  ),
                ],
                if (_isPending && pendingTagAtBottom) ...[
                  const SizedBox(height: 10),
                  _buildPendingTag(),
                ],
              ],
            ),
          ),
          if (showFooter)
            Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                10,
                14,
                footer == null ? 14 : 10,
              ),
              child: FeedPostFooter(
                post: post,
                onReact: onReact,
                onComment: onComment,
                onShare: onShare,
                showCounts: post.status == FeedPostStatus.published,
              ),
            ),
          if (footer != null)
            Padding(
              padding: EdgeInsets.fromLTRB(14, showFooter ? 0 : 10, 14, 14),
              child: footer,
            )
          else if (!showFooter)
            const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final author = post.author;
    // Nama atau avatar pembuat membuka profilnya (kecuali akun resmi/moderator tanpa profil sales).
    void openProfile() {
      if (linkAuthorProfile && author.id > 0 && !author.isOfficial) {
        context.pushNamed(
          'marketingFeedProfile',
          queryParameters: {'user_id': '${author.id}'},
        );
      }
    }

    final subtitle = switch (post.status) {
      FeedPostStatus.published => DateHelper.timeAgo(post.publishAt),
      FeedPostStatus.scheduled =>
        'Terjadwal · ${DateHelper.relativeDayTime(post.publishAt)}',
      FeedPostStatus.draft => 'Draft',
      _ => 'Dikirim ${DateHelper.timeAgo(post.submittedAt ?? post.publishAt).toLowerCase()}',
    };

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Seluruh blok author (avatar, nama, jabatan, waktu) satu area tap menuju profil.
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: openProfile,
            child: Row(
              children: [
                FeedAvatar(
                  name: author.name,
                  initials: author.initials,
                  photoUrl: author.photoUrl,
                  isModerator: author.isModerator,
                  // Ring winner hanya jika status winner author aktif (dari backend).
                  showWinnerBadge: kShowWinnerBadges && author.isActiveWinner,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      FeedAuthorBadgeRow(
                        badge: author.badge,
                        showWinner: author.isActiveWinner,
                        onWinnerTap: () => showFeedWinnerSheet(context, author),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (menu != null && menu!.isNotEmpty)
          feedActionMenu(menu!)
        else if (canReport)
          FeedReportMenuButton(post: post),
      ],
    );
  }

  /// Label status kiriman yang masih menunggu/ditolak, tampil sebagai pil berwarna lembut.
  Widget _buildPendingTag() {
    final rejected = post.status == FeedPostStatus.rejected;
    final color = Color(rejected ? redAccentColor : orangeAccentColor);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            rejected ? Icons.block : Icons.hourglass_top_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              rejected
                  ? 'Ditolak moderator'
                  : 'Menunggu tinjauan moderator',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkCard(BuildContext context) {
    final link = post.link!;
    // YouTube diputar inline seperti video postingan (WebView di mobile, iframe di web).
    final youtubeId = link.isYoutube ? youtubeVideoIdFromUrl(link.url) : null;
    final backendCover = post.thumbnail == null && !link.isYoutube
        ? FeedLinkDefaultThumb(platform: link.platform)
        : FeedMediaView(
            media: post.thumbnail ?? FeedMediaEntity(isVideo: link.isYoutube),
          );
    // Link YouTube biasa: thumbnail 16:9 dari YouTube (tanpa bar hitam). Shorts tetap pakai cover biasa.
    final cover = youtubeId != null && !link.url.contains('/shorts/')
        ? FeedYoutubeThumb(videoId: youtubeId, fallback: backendCover)
        : backendCover;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: _decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pembuat dan waktu tayang, sama seperti kiriman biasa.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: _buildHeader(context),
          ),
          // YouTube di feed hanya thumbnail (bukan pemutar), supaya tombol FAB dan "Ke atas" tidak tertutup WebView.
          // Tap thumbnail membuka halaman tonton (pemutar, judul, kanal, deskripsi).
          if (youtubeId != null)
            AspectRatio(
              aspectRatio: 1,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openFeedYoutubeWatch(context, post: post, videoId: youtubeId),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    cover,
                    const Center(
                      child: Icon(
                        Icons.play_circle_fill_rounded,
                        color: Colors.white,
                        size: 56,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          InkWell(
            onTap: () => youtubeId != null
                ? openFeedYoutubeWatch(context, post: post, videoId: youtubeId)
                : openExternalFeedLink(context, link.url),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // YouTube dan link website sama-sama thumbnail 1:1 (square), seperti di grid.
                if (youtubeId == null)
                  AspectRatio(aspectRatio: 1, child: cover),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (link.sourceLabel != null)
                        Text(
                          link.sourceLabel!.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: Color(grey2Color),
                          ),
                        ),
                      const SizedBox(height: 4),
                      // Judul + ikon pin di kanan kalau kiriman link ini disematkan.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              link.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (link.description != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          link.description!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(grey2Color),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (post.status == FeedPostStatus.published ||
              footer != null ||
              menu != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: FeedPostFooter(
                post: post,
                onReact: onReact,
                onComment: onComment,
                onShare: onShare,
                showCounts: post.status == FeedPostStatus.published,
              ),
            ),
          if (footer != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                0,
                14,
                14,
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// Teks caption — bagian yang diapit `**` ditampilkan tebal.
class FeedRichText extends StatelessWidget {
  final String text;
  final String? trailing;
  final TextStyle style;

  const FeedRichText(
    this.text, {
    super.key,
    this.trailing,
    this.style = const TextStyle(
      fontSize: 13.5,
      height: 1.5,
      color: Color(blackColor),
    ),
  });

  @override
  Widget build(BuildContext context) {
    // `**` = tebal, `__` = miring (bisa bersarang). Penanda tidak ditampilkan.
    final spans = <TextSpan>[
      for (final t in tokenizeFeedCaption(text))
        if (!t.marker)
          TextSpan(
            text: text.substring(t.start, t.end),
            style: TextStyle(
              fontWeight: t.bold ? FontWeight.bold : null,
              fontStyle: t.italic ? FontStyle.italic : null,
            ),
          ),
    ];
    return Text.rich(
      TextSpan(
        // Nunito Sans tidak punya glyph emoji: sediakan font cadangan emoji supaya tidak tampil kotak.
        style: style.copyWith(
          fontFamilyFallback: const [
            'Noto Color Emoji',
            'Apple Color Emoji',
            'Segoe UI Emoji',
          ],
        ),
        children: [
          ...spans,
          if (trailing != null)
            TextSpan(
              text: trailing,
              style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
            ),
        ],
      ),
    );
  }
}

class FeedPostFooter extends StatelessWidget {
  final FeedPostEntity post;
  final ValueChanged<FeedReaction>? onReact;
  final VoidCallback? onComment;
  final void Function(Rect? origin)? onShare;
  // Jumlah like dan komentar. Pengajuan (menunggu persetujuan) hanya menampilkan ikon.
  final bool showCounts;

  const FeedPostFooter({
    required this.post,
    this.onReact,
    this.onComment,
    this.onShare,
    this.showCounts = true,
  });

  @override
  Widget build(BuildContext context) {
    final s = post.settings;
    final liked = post.myReaction == FeedReaction.like;
    final disliked = post.myReaction == FeedReaction.dislike;
    final latest = post.latestComment;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Aksi yang dimatikan di post disembunyikan. Komentar tetap muncul kalau sudah ada
        // komentar, supaya komentar lama masih bisa dibaca.
        Row(
          children: [
            if (s.allowLike)
              _action(
                icon: liked ? Icons.favorite : Icons.favorite_border,
                label: showCounts ? '${post.likeCount}' : '',

                color: liked ? const Color(redAccentColor) : null,
                onTap: () => onReact?.call(FeedReaction.like),
              ),
            // Dislike: hanya ikon yang tampil, angkanya disembunyikan.
            if (s.allowDislike)
              _action(
                icon: disliked ? Icons.thumb_down : Icons.thumb_down_outlined,
                label: '',
                color: disliked ? const Color(orangeAccentColor) : null,
                onTap: () => onReact?.call(FeedReaction.dislike),
              ),
            if (s.allowComment || post.commentCount > 0)
              _action(
                icon: Icons.chat_bubble_outline,
                label: showCounts ? '${post.commentCount}' : '',
                onTap: onComment,
              ),
            if (s.allowShare)
              _action(
                icon: Icons.share_outlined,
                label: '',
                onTap: onShare == null
                    ? null
                    : () => onShare!(_rectOf(context)),
                trailingGap: false,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (showCounts && (s.allowComment || post.commentCount > 0)) ...[
          if (latest != null) ...[
            GestureDetector(
              onTap: onComment,
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: Color(blackColor),
                  ),
                  children: [
                    TextSpan(
                      text: latest.author.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: ' ${latest.text}'),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 6),
          ],
          GestureDetector(
            onTap: onComment,
            child: Text(
              post.commentCount > 0
                  ? 'Lihat semua ${post.commentCount} komentar'
                  : 'Jadi yang pertama berkomentar',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(grey2Color),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    Color? color,
    VoidCallback? onTap,
    bool trailingGap = true,
  }) {
    final c = color ?? const Color(grey2Color);
    final iconWidget = Icon(icon, size: 18, color: c);
    return Padding(
      padding: EdgeInsets.only(right: trailingGap ? 12 : 0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              if (label.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: c,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
