import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/utils/widget/shimmer_loading.dart';
import 'package:progress_group/core/network/auth_token_cache.dart';
import 'package:progress_group/core/services/analytics_service.dart';
import 'package:progress_group/core/utils/helpers/permissions_helper.dart';
import 'package:progress_group/features/auth/presentation/state/auth/auth_bloc.dart';
import 'package:progress_group/features/auth/presentation/state/auth/auth_state.dart';
import 'package:progress_group/core/utils/widget/custom_header.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_bloc.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_event.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_state.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_bloc.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_event.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_state.dart';
import 'package:progress_group/features/contact/presentation/state/whatsapp_activity/whatsapp_unread_summary_bloc.dart';
import 'package:progress_group/features/contact/presentation/state/whatsapp_activity/whatsapp_unread_summary_state.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/fame_program_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/core/utils/route_observer.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_live/fame_focus.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_report/feed_report_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/marketing_feed/marketing_feed_state.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_comment_sheet.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_grid_tile.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_avatar.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_create_tabs.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_manage_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_post_card.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_report_button.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_review_actions.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/fame_programs_section.dart';
import 'package:progress_group/features/marketing-feed/presentation/feed_share.dart';
import 'package:progress_group/features/marketing-feed/presentation/pages/detail/index.dart';
// import 'package:progress_group/features/marketing-feed/presentation/widgets/progress_funnel_card.dart';

/// Toggle tampilan list/grid di Home. Dimatikan dulu; ubah ke true untuk menampilkannya lagi.
const bool kShowFeedViewToggle = true;

/// Kartu Wall of Fame (postingan type fame) di Home. Dimatikan sementara untuk debug; ubah ke true untuk menampilkannya lagi.
const bool kShowFameInFeed = true;

/// Home = Marketing Feed: ajakan bagikan momen, Progress Kamu, Wall of Fame, lalu aliran feed.
/// Dashboard lama sekarang ada di menu Report (`/report`).
class MarketingFeedPage extends StatefulWidget {
  const MarketingFeedPage({super.key});

  @override
  State<MarketingFeedPage> createState() => _MarketingFeedPageState();
}

/// Jarak scroll (px) setelah tombol "kembali ke atas" mulai muncul.
const double _kShowToTopOffset = 400;

class _MarketingFeedPageState extends State<MarketingFeedPage> with RouteAware {
  final _scrollController = ScrollController();
  bool _showToTop = false;
  // Diset saat form Buat Konten dibuka. Saat kembali (termasuk setelah pindah tab yang memakai pushReplacement),
  // feed dimuat ulang supaya kiriman yang baru disimpan langsung tampil.
  bool _refreshOnReturn = false;
  // Key per kartu Wall of Fame, supaya kartu yang dituju notifikasi bisa dicari dan di-scroll.
  final _fameKeys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    AnalyticsService.logScreenView('marketing_feed');
    _scrollController.addListener(_onScroll);
    _loadHeaderData();
    context.read<MarketingFeedCubit>().fetch();
    // Hak akses Wall of Fame untuk tab "Wall of Fame" di Post Baru dan Kiriman Saya.
    FeedCreateTabs.refreshFameAccess(context);
    FameFocus.cardId.addListener(_onFameFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onFameFocus());
  }

  /// Dipanggil saat notifikasi pemenang di-tap: Home sudah terbuka, jadi cukup cari kartunya lalu scroll ke sana.
  void _onFameFocus() {
    final id = FameFocus.cardId.value;
    if (id == null || !mounted) return;
    _focusFameCard(id, attempt: 0);
  }

  void _focusFameCard(int id, {required int attempt}) {
    if (!mounted) return;
    final key = _fameKeys[id];
    final ctx = key?.currentContext;
    if (ctx != null) {
      FameFocus.cardId.value = null;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
        alignment: 0.1,
      );
      return;
    }
    // Kartu belum dibangun (ListView membangun item saat terlihat). Lompat perkiraan ke posisinya dulu,
    // lalu coba lagi di frame berikutnya. Berhenti setelah beberapa kali supaya tidak berputar terus.
    if (attempt > 8) {
      FameFocus.cardId.value = null;
      return;
    }
    final state = context.read<MarketingFeedCubit>().state;
    final index = state.homeOrder.indexWhere((r) => r.type == 'fame' && r.id == id);
    if (index < 0) {
      FameFocus.cardId.value = null;
      return;
    }
    if (_scrollController.hasClients) {
      final target = (index + 1) * 320.0;
      _scrollController.jumpTo(target.clamp(0.0, _scrollController.position.maxScrollExtent));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusFameCard(id, attempt: attempt + 1));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    if (!_refreshOnReturn) return;
    _refreshOnReturn = false;
    _refresh();
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    FameFocus.cardId.removeListener(_onFameFocus);
    _scrollController.dispose();
    super.dispose();
  }

  /// Data untuk badge lonceng notifikasi di header (sebelumnya dimuat oleh Dashboard).
  void _loadHeaderData() {
    final profileState = context.read<ProfileBloc>().state;
    if (profileState is! ProfileLoaded && profileState is! ProfileLoading) {
      context.read<ProfileBloc>().add(GetProfileEvent());
    }
    final isSales =
        profileState is! ProfileLoaded ||
        profileState.profile.salesPersonId != null;
    if (isSales &&
        context.read<NotifActivityBloc>().state.status !=
            ActivityStatus.loaded) {
      context.read<NotifActivityBloc>().add(
        const FetchActivitiesEvent(isRefresh: true),
      );
    }
  }

  void _onScroll() {
    final showToTop = _scrollController.position.pixels > _kShowToTopOffset;
    if (showToTop != _showToTop) {
      setState(() => _showToTop = showToTop);
    }
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      final state = context.read<MarketingFeedCubit>().state;
      if (state.status == MarketingFeedStatus.loaded) {
        context.read<MarketingFeedCubit>().loadMore();
      }
    }
  }

  Future<void> _refresh() => context.read<MarketingFeedCubit>().fetch();


  /// Buka halaman lewat tombol + atau sidebar; feed dimuat ulang begitu kembali.
  /// Tidak memakai hasil `true` dari form: pindah tab Buat Konten memakai pushReplacement, jadi hasil
  /// simpan tidak sampai ke sini. Karena itu feed selalu dimuat ulang saat kembali.
  Future<void> _open(String routeName) async {
    _refreshOnReturn = true;
    await context.pushNamed<bool>(routeName);
    if (!mounted) return;
    await _refresh();
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// Kelola kiriman (dulu menu "Feeds" di sidebar). Dibuka dengan push supaya tombol kembali di halaman itu tetap jalan.
  Future<void> _openSubmissions() async {
    AnalyticsService.logEvent('marketing_feed_open_submissions');
    _refreshOnReturn = true;
    await context.push<bool>('/marketing-feed/my-submissions');
    if (!mounted) return;
    await _refresh();
  }

  /// Tombol + menawarkan dua pilihan: Buat Konten (form postingan) atau Kelola Kiriman (daftar kiriman).
  void _onFabTap() {
    AnalyticsService.logEvent('marketing_feed_fab');
    final isApprover = PermissionsHelper.canApproveMarketingFeed;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(whiteColor),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Post Baru hanya untuk yang punya izin membuat postingan, polling, atau link.
              // Dibuka ke form pertama yang diizinkan (route form menolak tanpa izin yang sesuai).
              if (PermissionsHelper.canCreateMarketingPost ||
                  PermissionsHelper.canCreateMarketingPoll ||
                  PermissionsHelper.canCreateMarketingLink) ...[
                _FabChoiceTile(
                  icon: Icons.edit_square,
                  color: const Color(successColor),
                  title: 'Post Baru',
                  subtitle: 'Tulis postingan, polling, atau link baru',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _open(
                      PermissionsHelper.canCreateMarketingPost
                          ? 'marketingFeedPostForm'
                          : PermissionsHelper.canCreateMarketingPoll
                          ? 'marketingFeedPollForm'
                          : 'marketingFeedLinkForm',
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
              _FabChoiceTile(
                icon: Icons.folder_open_rounded,
                color: const Color(primaryColor),
                title: 'Kelola Feeds',
                subtitle: isApprover
                    ? 'Tinjau, ubah, dan atur tayang kiriman'
                    : 'Lihat dan ubah kiriman Anda',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openSubmissions();
                },
              ),
              // Kalender Jadwal hanya untuk moderator (permission Modify).
              if (PermissionsHelper.canViewMarketingCalendar) ...[
                const SizedBox(height: 8),
                _FabChoiceTile(
                  icon: Icons.calendar_month_outlined,
                  color: const Color(orangeAccentColor),
                  title: 'Kalender Jadwal',
                  subtitle: 'Lihat jadwal tayang kiriman',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    AnalyticsService.logEvent('marketing_feed_open_calendar');
                    _open('marketingFeedCalendar');
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _react(FeedPostEntity post, FeedReaction reaction) async {
    AnalyticsService.logEvent('marketing_feed_${reaction.name}');
    final error = await context.read<MarketingFeedCubit>().react(
      post.id,
      reaction,
    );
    if (error != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _openComments(FeedPostEntity post) async {
    AnalyticsService.logEvent('marketing_feed_open_comments');
    final cubit = context.read<MarketingFeedCubit>();
    await showFeedCommentSheet(context, post);
    cubit.reloadPost(post.id);
  }

  void _share(FeedPostEntity post, Rect? origin) {
    AnalyticsService.logEvent('marketing_feed_share');
    FeedShare.sharePost(context, post, origin: origin);
  }

  /// false = tampilan daftar (default), true = grid gaya Explore Instagram.
  bool _gridView = false;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: Stack(
              children: [
                BlocBuilder<MarketingFeedCubit, MarketingFeedState>(
                  builder: (context, state) => RefreshIndicator(
                    onRefresh: () async {
                      AnalyticsService.logEvent('marketing_feed_refresh');
                      await _refresh();
                    },
                    child: _buildList(state),
                  ),
                ),
                // Tinggi sama dengan FAB (56) supaya pusat tombol "Ke atas" sejajar dengan FAB.
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  height: 56,
                  child: _buildScrollToTop(),
                ),
                Positioned(right: 16, bottom: 16, child: _buildFab()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return BlocBuilder<NotifActivityBloc, ActivityState>(
      builder: (context, notifState) {
        return BlocBuilder<WhatsappActivityBloc, WhatsappActivityState>(
          builder: (context, whatsappState) {
            final hasUnseenNotif = notifState.activities.any(
              (a) => !notifState.seenActivityIds.contains(a.activityId),
            );
            final showBadge = hasUnseenNotif || whatsappState.data.isNotEmpty;
            return customHeader(
              context,
              'Feeds',
              iconRight: Icons.menu,
              iconRightOnTap: () {
                AnalyticsService.logEvent('marketing_feed_open_menu');
                Scaffold.of(context).openDrawer();
              },
              // Cari dan toggle list/grid berdampingan. Kalender Jadwal ada di menu tombol + (FAB).
              extraActions: [
                IconButton(
                  tooltip: 'Cari',
                  icon: const Icon(Icons.search, size: 24),
                  onPressed: () {
                    AnalyticsService.logEvent('marketing_feed_open_search');
                    context.pushNamed('marketingFeedSearch');
                  },
                ),
                if (kShowFeedViewToggle) _buildViewToggleButton(),
              ],
              iconLeft: Icons.notifications_none_rounded,
              showBadgeLeft: showBadge,
              iconLeftOnTap: () {
                AnalyticsService.logEvent('marketing_feed_open_notifications');
                context.pushNamed('notif');
              },
              // Tombol profil hanya untuk user yang punya izin ProfileFeed (default kosong sampai izin dimuat).
              // BlocBuilder: header dibangun ulang saat izin masuk (PermissionsLoaded).
              trailing: BlocBuilder<AuthBloc, AuthState>(
                builder: (context, _) => PermissionsHelper.canProfileMarketingFeed
                    ? _ProfileAvatarButton(
                        onTap: () {
                          AnalyticsService.logEvent('marketing_feed_open_profile');
                          context.go('/marketing-feed/profile');
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPostCard(FeedPostEntity post) {
    final canModerate =
        post.status == FeedPostStatus.published &&
        (PermissionsHelper.canDeleteMarketingFeed || PermissionsHelper.canApproveMarketingFeed);
    if (!canModerate) {
      // Menu titik tiga (Laporkan) untuk semua kiriman tayang, termasuk milik sendiri.
      // Izin ReportOwn dicek backend (403), bukan di Flutter.
      return _postCard(post, canReport: post.status == FeedPostStatus.published);
    }
    // Moderator: Laporkan, Hapus, dan Unpublish digabung di satu menu titik tiga.
    return BlocBuilder<FeedReportCubit, FeedReportState>(
      builder: (context, reports) => _postCard(post, menu: _moderationMenu(context, post, reports)),
    );
  }

  FeedPostCard _postCard(
    FeedPostEntity post, {
    bool canReport = false,
    List<FeedCardAction>? menu,
  }) {
    return FeedPostCard(
      key: ValueKey(post.id),
      post: post,
      onReact: (reaction) => _react(post, reaction),
      onComment: () => _openComments(post),
      onShare: (origin) => _share(post, origin),
      onVote: (indexes) {
        AnalyticsService.logEvent('marketing_feed_vote');
        return context.read<MarketingFeedCubit>().vote(post.id, indexes);
      },
      canReport: canReport,
      menu: menu,
    );
  }

  /// Kartu Wall of Fame di Home. Moderator mendapat menu Laporkan, Hapus, dan Unpublish.
  Widget _buildFameCard(FameEntryEntity fame) {
    final key = _fameKeys.putIfAbsent(fame.id, () => GlobalKey());
    if (!PermissionsHelper.canApproveMarketingFeed) {
      return FameEntryTile(key: key, entry: fame);
    }
    return BlocBuilder<FeedReportCubit, FeedReportState>(
      builder: (context, reports) => FameEntryTile(
        key: key,
        entry: fame,
        menu: _fameModerationMenu(context, fame, reports),
      ),
    );
  }

  List<FeedCardAction> _fameModerationMenu(
    BuildContext context,
    FameEntryEntity fame,
    FeedReportState reports,
  ) {
    final reported = fame.myReport || reports.reportedFameIds.contains(fame.id);
    return [
      FeedCardAction(
        label: reported ? 'Sudah dilaporkan' : 'Laporkan',
        icon: reported ? Icons.check : Icons.flag_outlined,
        color: const Color(grey2Color),
        onPressed: reported ? null : () => showReportFameDialog(context, fame),
      ),
      FeedCardAction(
        label: 'Hapus',
        icon: Icons.delete_outline_rounded,
        color: const Color(redAccentColor),
        onPressed: () => _deleteFame(context, fame.id),
      ),
      FeedCardAction(
        label: 'Unpublish',
        icon: Icons.visibility_off_outlined,
        color: const Color(primaryColor),
        onPressed: () => _unpublishFame(context, fame.id),
      ),
    ];
  }

  Future<void> _deleteFame(BuildContext context, int cardId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kartu Wall of Fame?'),
        content: const Text('Kartu yang dihapus tidak tampil lagi di feed.'),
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
    if (ok != true || !context.mounted) return;
    final error = await context.read<MarketingFeedCubit>().deleteFame(cardId);
    if (!context.mounted) return;
    _showSnack(context, error ?? 'Wall of Fame dihapus');
  }

  Future<void> _unpublishFame(BuildContext context, int cardId) async {
    final error = await context.read<MarketingFeedCubit>().unpublishFame(cardId);
    if (!context.mounted) return;
    _showSnack(context, error ?? 'Kartu dikembalikan ke draf');
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Menu moderator untuk kiriman tayang: Laporkan (atau Sudah dilaporkan), Hapus, dan Unpublish sesuai izin.
  List<FeedCardAction> _moderationMenu(
    BuildContext context,
    FeedPostEntity post,
    FeedReportState reports,
  ) {
    final cubit = context.read<MarketingFeedCubit>();
    final reported = post.reportedByMe || reports.reportedIds.contains(post.id);
    return [
      FeedCardAction(
        label: reported ? 'Sudah dilaporkan' : 'Laporkan',
        icon: reported ? Icons.check : Icons.flag_outlined,
        color: const Color(grey2Color),
        onPressed: reported ? null : () => showReportPostDialog(context, post),
      ),
      if (PermissionsHelper.canDeleteMarketingFeed)
        FeedCardAction(
          label: 'Hapus',
          icon: Icons.delete_outline_rounded,
          color: const Color(redAccentColor),
          onPressed: () => deleteFeed(context, cubit.moderate, post.id),
        ),
      if (PermissionsHelper.canApproveMarketingFeed)
        FeedCardAction(
          label: 'Unpublish',
          icon: Icons.visibility_off_outlined,
          color: const Color(primaryColor),
          onPressed: () => unpublishFeed(context, cubit.moderate, post.id),
        ),
    ];
  }

  /// Urutan Home 100% dari server (state.homeOrder). Tidak ada pengurutan ulang di klien.
  Widget _buildList(MarketingFeedState state) {
    final postById = {
      for (final p in [...state.pinnedPosts, ...state.posts]) p.id: p,
    };
    // Kosong saat kShowFameInFeed = false: daftar dan grid otomatis melewati kartu fame.
    final fameById = {
      if (kShowFameInFeed)
        for (final prog in state.famePrograms)
          for (final cat in prog.categories)
            for (final e in cat.entries) e.id: e,
    };

    final children = <Widget>[
      // // Progress Kamu: di paling atas Home (sesuai prototype), di atas kiriman dan Wall of Fame.
      // ProgressFunnelCard(
      //   funnel: state.funnel,
      //   onOpenReport: () => context.pushNamed('report'),
      // ),
      if (state.homeOrder.isEmpty) _buildFeedStatus(state),
      for (final ref in state.homeOrder)
        if (ref.type == 'post' && postById[ref.id] != null)
          _buildPostCard(postById[ref.id]!)
        else if (ref.type == 'fame' && fameById[ref.id] != null)
          _buildFameCard(fameById[ref.id]!),
      if (state.hasMore && state.posts.isNotEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
    ];


    if (_gridView) return _buildGrid(state, postById, fameById);

    return ListView.separated(
      controller: _scrollController,
      // Wajib supaya tarik-refresh tetap jalan walau isinya belum bisa di-scroll.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      itemCount: children.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => children[i],
    );
  }

  /// Tombol toggle list/grid di header. Ikonnya menunjukkan tampilan yang akan dibuka (seperti Instagram).
  Widget _buildViewToggleButton() {
    return IconButton(
      tooltip: _gridView ? 'Tampilan daftar' : 'Tampilan grid',
      icon: Icon(
        _gridView ? Icons.view_stream_rounded : Icons.dashboard_rounded,
        size: 24,
      ),
      onPressed: () => setState(() => _gridView = !_gridView),
    );
  }

  /// Tampilan grid. Urutan sama dengan list (homeOrder dari server). Kiriman dibuka ke halaman detail,
  /// Wall of Fame membuka media-nya di layar penuh.
  Widget _buildGrid(
    MarketingFeedState state,
    Map<int, FeedPostEntity> postById,
    Map<int, FameEntryEntity> fameById,
  ) {
    final refs = [
      for (final ref in state.homeOrder)
        if ((ref.type == 'post' && postById[ref.id] != null) ||
            (ref.type == 'fame' && fameById[ref.id] != null))
          ref,
    ];

    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                // Progress Kamu disembunyikan sementara.
                // ProgressFunnelCard(
                //   funnel: state.funnel,
                //   onOpenReport: () => context.pushNamed('report'),
                // ),
                if (state.homeOrder.isEmpty) _buildFeedStatus(state),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(2, 12, 2, 92),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
            ),
            itemCount: refs.length,
            itemBuilder: (_, i) {
              final ref = refs[i];
              if (ref.type == 'post') {
                final post = postById[ref.id]!;
                return FeedPostGridTile(
                  key: ValueKey('grid-post-${post.id}'),
                  post: post,
                  onTap: () => context.pushNamed(
                    'marketingFeedDetail',
                    queryParameters: {'feed_post_id': post.id.toString()},
                  ),
                );
              }
              final fame = fameById[ref.id]!;
              return FeedFameGridTile(
                key: ValueKey('grid-fame-${fame.id}'),
                fame: fame,
                // Tap kartu fame membuka detail dulu (bukan langsung media layar penuh).
                onTap: () => context.pushNamed(
                  'marketingFeedDetail',
                  extra: fameListCardFromEntry(fame),
                ),
              );
            },
          ),
        ),
        if (state.hasMore && state.posts.isNotEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }


  Widget _buildFeedStatus(MarketingFeedState state) {
    if (state.status == MarketingFeedStatus.error) {
      return Column(
        children: [
          Text(
            state.errorMessage ?? 'Gagal memuat Marketing Feed.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(grey4Color)),
          ),
          TextButton(onPressed: _refresh, child: const Text('Coba lagi')),
        ],
      );
    }
    if (state.status == MarketingFeedStatus.loaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Belum ada konten di Marketing Feed.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(grey4Color)),
        ),
      );
    }
    // Daftar Feed sudah punya padding 16 di sekelilingnya, jadi shimmer tidak menambah padding lagi.
    return buildPostFeedShimmer(padding: EdgeInsets.zero);
  }

  /// Tombol di tengah bawah; muncul setelah scroll cukup jauh, tap = kembali ke atas.
  Widget _buildScrollToTop() {
    return Center(
      child: IgnorePointer(
        ignoring: !_showToTop,
        child: AnimatedOpacity(
          opacity: _showToTop ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: AnimatedSlide(
            offset: _showToTop ? Offset.zero : const Offset(0, 0.5),
            duration: const Duration(milliseconds: 200),
            child: Material(
              color: const Color(primaryColor),
              elevation: 4,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  AnalyticsService.logEvent('marketing_feed_scroll_to_top');
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOut,
                  );
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_upward_rounded,
                        size: 18,
                        color: Color(whiteColor),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Ke atas',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(whiteColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFab() {
    return SizedBox(
      width: 56,
      height: 56,
      child: FloatingActionButton(
        heroTag: 'marketing_feed_fab',
        onPressed: _onFabTap,
        backgroundColor: const Color(primaryColor),
        shape: const CircleBorder(),
        child: const Icon(Icons.grid_view_rounded, size: 24, color: Color(whiteColor)),
      ),
    );
  }
}

/// Satu pilihan di sheet tombol + (Buat Konten atau Kelola Kiriman).
class _FabChoiceTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FabChoiceTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: Color(grey2Color)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar profil pengguna di header (foto, atau inisial nama kalau belum ada foto).
class _ProfileAvatarButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ProfileAvatarButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final profile = state is ProfileLoaded ? state.profile : null;
        final photoUrl = profile?.photoUrl;
        Widget fallback() => profile == null
            ? _fallbackIcon()
            : FeedAvatar(name: profile.fullName, size: 32);
        return SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: photoUrl != null && photoUrl.isNotEmpty
                  ? ClipOval(
                      child: Image.network(
                        photoUrl,
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        headers: AuthTokenCache.getAuthHeadersFor(photoUrl),
                        loadingBuilder: (_, child, progress) =>
                            progress == null ? child : fallback(),
                        errorBuilder: (_, __, ___) => fallback(),
                      ),
                    )
                  : fallback(),
            ),
          ),
        );
      },
    );
  }

  Widget _fallbackIcon() => const Icon(
    Icons.account_circle_outlined,
    size: 32,
    color: Color(grey2Color),
  );
}
