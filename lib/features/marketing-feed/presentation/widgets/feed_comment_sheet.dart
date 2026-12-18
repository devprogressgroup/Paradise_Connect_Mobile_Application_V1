import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/core/utils/helpers/permissions_helper.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_winner_badge.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_bloc.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_state.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_comment_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_comments/feed_comments_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_comments/feed_comments_state.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_manage_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_section.dart';

/// Buka sheet komentar sebuah post. Future selesai saat sheet ditutup.
Future<void> showFeedCommentSheet(BuildContext context, FeedPostEntity post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FeedCommentSheet(
      targetId: post.id,
      fameCard: false,
      allowComment: post.settings.allowComment,
      allowReply: post.settings.allowReply,
      commentCount: post.commentCount,
    ),
  );
}

/// Buka sheet komentar kartu Wall of Fame (like & komentar seperti kiriman biasa).
/// [onCountChanged] dipanggil dengan jumlah komentar terbaru setiap kali user mengirim komentar.
Future<void> showFameCommentSheet(
  BuildContext context, {
  required int cardId,
  required int commentCount,
  ValueChanged<int>? onCountChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FeedCommentSheet(
      targetId: cardId,
      fameCard: true,
      allowComment: true,
      allowReply: true,
      commentCount: commentCount,
      onCountChanged: onCountChanged,
    ),
  );
}

class FeedCommentSheet extends StatefulWidget {
  /// Id kiriman, atau id kartu Wall of Fame kalau [fameCard].
  final int targetId;
  final bool fameCard;
  final bool allowComment;
  final bool allowReply;

  /// Jumlah komentar dari data target (dipakai sebelum halaman komentar termuat).
  final int commentCount;
  final ValueChanged<int>? onCountChanged;

  const FeedCommentSheet({
    super.key,
    required this.targetId,
    required this.fameCard,
    required this.allowComment,
    required this.allowReply,
    required this.commentCount,
    this.onCountChanged,
  });

  @override
  State<FeedCommentSheet> createState() => _FeedCommentSheetState();
}

class _FeedCommentSheetState extends State<FeedCommentSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scrollController = ScrollController();
  FeedCommentEntity? _replyTo;

  bool get _allowReply => widget.allowReply;

  /// Moderator (izin ApproveReject) boleh menyembunyikan dan menghapus komentar kiriman maupun Wall of Fame,
  /// dan hanya dia yang melihat komentar tersembunyi.
  bool get _canModerateComments => PermissionsHelper.canApproveMarketingFeed;

  /// Komentar tersembunyi dibuang untuk non-moderator.
  List<FeedCommentEntity> _visible(List<FeedCommentEntity> list) =>
      _canModerateComments ? list : list.where((c) => !c.isHidden).toList();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _cubit = context.read<FeedCommentsCubit>();
    print('FeedCommentSheet: load comments for targetId=${widget.targetId}, fameCard=${widget.fameCard}');
    _cubit.load(widget.targetId, fameCard: widget.fameCard);
    // Komentar baru muncul selama sheet terbuka.
    _cubit.startLive();
  }

  late final FeedCommentsCubit _cubit;

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<FeedCommentsCubit>().loadMore();
    }
  }

  Future<void> _toggleLike(int commentId) async {
    final error = await context.read<FeedCommentsCubit>().toggleLike(commentId);
    if (error != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _moderate(FeedCommentEntity comment, String action, {bool isFame = false}) async {
    if (action == 'del') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hapus komentar?'),
          content: const Text('Komentar yang dihapus tidak bisa dikembalikan.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final error = await context.read<FeedCommentsCubit>().moderateComment(
      comment.id,
      action,
      isFame: isFame,
    );
    if (error != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  void dispose() {
    _cubit.stopLive();
    _controller.dispose();
    _focus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final parentId = _replyTo?.id;
    final error = await context.read<FeedCommentsCubit>().send(
      text,
      parentId: parentId,
    );
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    widget.onCountChanged?.call(
      context.read<FeedCommentsCubit>().state.totalCount,
    );
    _controller.clear();
    setState(() => _replyTo = null);
    if (parentId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _startReply(FeedCommentEntity comment) {
    setState(() => _replyTo = comment);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          color: Color(whiteColor),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: BlocBuilder<FeedCommentsCubit, FeedCommentsState>(
          builder: (context, state) {
            return Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: const Color(greyShade300),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          state.status == FeedCommentsStatus.loaded
                              // Balasan halaman berikutnya belum termuat, jadi pakai angka dari post.
                              ? 'Komentar (${state.hasMore ? widget.commentCount : state.totalCount})'
                              : 'Komentar',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(grey10Color)),
                if (!_allowReply)
                  Container(
                    width: double.infinity,
                    color: const Color(roNoticeInfoBgColor),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info,
                          size: 16,
                          color: Color(roNoticeInfoTextColor),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Balasan komentar dinonaktifkan moderator untuk post ini.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(roNoticeInfoTextColor),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(child: _buildList(state)),
                if (_replyTo != null) _buildReplyingBar(),
                if (widget.allowComment)
                  _buildInput(state)
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    color: const Color(grey11Color),
                    alignment: Alignment.center,
                    child: const Text(
                      'Komentar dinonaktifkan untuk post ini.',
                      style: TextStyle(fontSize: 12, color: Color(grey2Color)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildList(FeedCommentsState state) {
    final comments = _visible(state.comments);
    if (state.status == FeedCommentsStatus.loading ||
        state.status == FeedCommentsStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.status == FeedCommentsStatus.error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.errorMessage ?? 'Gagal memuat komentar.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(grey4Color)),
            ),
            TextButton(
              onPressed: () => context.read<FeedCommentsCubit>().load(
                widget.targetId,
                fameCard: widget.fameCard,
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    if (comments.isEmpty) {
      return const SingleChildScrollView(
        child: FeedEmptyState(
          icon: Icons.chat_bubble_outline,
          title: 'Belum ada komentar',
          message: 'Jadi yang pertama memberi semangat!',
        ),
      );
    }
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: comments.length + (state.hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        if (i >= comments.length) {
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return _buildComment(comments[i], isReply: false);
      },
    );
  }

  Widget _buildComment(FeedCommentEntity comment, {required bool isReply}) {
    final author = comment.author;
    return Padding(
      padding: EdgeInsets.only(top: isReply ? 10 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FeedAvatar(
            name: author.name,
            initials: author.initials,
            photoUrl: author.photoUrl,
            isModerator: author.isModerator,
            size: 30,
            showWinnerBadge: kShowWinnerBadges,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Color(
                      author.isModerator ? blueShade50Color : grey11Color,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(14),
                      bottomLeft: Radius.circular(14),
                      bottomRight: Radius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  author.name,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (author.isOfficial) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(primaryColor),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Resmi',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: Color(whiteColor),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            comment.text,
                            style: const TextStyle(fontSize: 13, height: 1.45),
                          ),
                        ],
                      ),
                      Spacer(),
                      if (_canModerateComments) ...[
                        const SizedBox(width: 4),
                        feedActionMenu([
                          FeedCardAction(
                            label: comment.isHidden ? 'Tampilkan' : 'Sembunyikan',
                            icon: comment.isHidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: const Color(primaryColor),
                            onPressed: () => _moderate(
                              comment,
                              comment.isHidden ? 'unhide' : 'hide',
                              isFame: widget.fameCard,
                            ),
                          ),
                          FeedCardAction(
                            label: 'Hapus',
                            icon: Icons.delete_outline_rounded,
                            color: const Color(redAccentColor),
                            onPressed: () => _moderate(comment, 'del', isFame: widget.fameCard,),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 4),
                  child: Row(
                    children: [
                      Text(
                        DateHelper.timeAgo(comment.createdAt),
                        style: _metaStyle,
                      ),
                      if (comment.isHidden) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            comment.hiddenByName == null
                                ? 'Disembunyikan'
                                : 'Disembunyikan oleh ${comment.hiddenByName}',
                            style: _metaStyle.copyWith(
                              color: const Color(redAccentColor),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: () => _toggleLike(comment.id),
                        child: Text(
                          '${comment.isLiked ? 'Disukai' : 'Suka'}${comment.likeCount > 0 ? ' · ${comment.likeCount}' : ''}',
                          style: _metaStyle.copyWith(
                            fontWeight: FontWeight.w800,
                            color: comment.isLiked
                                ? const Color(redAccentColor)
                                : null,
                          ),
                        ),
                      ),
                      if (_allowReply && !isReply) ...[
                        const SizedBox(width: 14),
                        GestureDetector(
                          onTap: () => _startReply(comment),
                          child: Text(
                            'Balas',
                            style: _metaStyle.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                     
                    ],
                  ),
                ),
                if (!isReply && _visible(comment.replies).isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.only(left: 10),
                    decoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: Color(grey10Color), width: 2),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (final r in _visible(comment.replies))
                          _buildComment(r, isReply: true),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _metaStyle = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    color: Color(grey2Color),
  );

  Widget _buildReplyingBar() {
    return Container(
      color: const Color(grey11Color),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
                children: [
                  const TextSpan(text: 'Membalas '),
                  TextSpan(
                    text: _replyTo!.author.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _replyTo = null),
          ),
        ],
      ),
    );
  }

  Widget _buildInput(FeedCommentsState state) {
    final profile = context.read<ProfileBloc>().state;
    final myName = profile is ProfileLoaded ? profile.profile.fullName : 'Kamu';
    final myPhoto = profile is ProfileLoaded ? profile.profile.photoUrl : null;
    final firstName = myName.trim().split(RegExp(r'\s+')).first;
    final loaded =
        state.status == FeedCommentsStatus.loaded ||
        state.status == FeedCommentsStatus.loadingMore;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(grey10Color))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            FeedAvatar(name: myName, photoUrl: myPhoto, size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: loaded,
                maxLength: 1000,
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _replyTo != null
                      ? 'Balas ${_replyTo!.author.name}…'
                      : 'Tulis komentar sebagai $firstName…',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Color(grey4Color),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: const BorderSide(color: Color(greyShade300)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: const BorderSide(color: Color(greyShade300)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: const BorderSide(color: Color(primaryColor)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              height: 38,
              child: Material(
                color: const Color(primaryColor),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: loaded && !state.isSending ? _send : null,
                  child: state.isSending
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(whiteColor),
                          ),
                        )
                      : const Icon(
                          Icons.send,
                          size: 18,
                          color: Color(whiteColor),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
