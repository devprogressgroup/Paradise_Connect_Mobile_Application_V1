import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/network/api_constants.dart';
import 'package:progress_group/core/services/analytics_service.dart';
import 'package:progress_group/core/utils/helpers/app_time.dart';
import 'package:progress_group/core/utils/helpers/permissions_helper.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/save_feed_post_params.dart';
import 'package:progress_group/features/marketing-feed/presentation/pages/calendar/calendar_route_args.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_audience/feed_audience_lookup.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_compose/feed_compose_cubit.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_audience_picker.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_compose_fields.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_create_tabs.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_formatted_text_controller.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_moderator_form_scaffold.dart';

/// Batas media kiriman dari /settings (MAX_MEDIA_POST). 0 kalau setting belum dimuat.
int get _maxMedia => ApiConstants.maxMediaPost ?? 0;
const _maxCaption = 2000;

/// Postingan: foto/video + caption + pengaturan interaksi (permission CreatePost).
/// Target township hanya tampil dengan permission SetTownship, waktu tayang hanya dengan SetSchedule.
/// Kiriman baru dikirim lewat /submit: permission SkipReview dicentang = langsung tayang, tidak = menunggu approval.
/// Edit draft/terjadwal (post != null) tetap lewat jalur moderator. Pop `true` kalau tersimpan.
class FeedPostFormPage extends StatefulWidget {
  final FeedPostEntity? post;

  /// Tanggal tayang awal dari Kalender Jadwal (null = tidak dari kalender).
  final DateTime? initialScheduledAt;

  /// Dibuka dari Kalender Jadwal: kiriman baru disimpan lewat jalur moderator (langsung atau terjadwal),
  /// bukan lewat antrean review sales.
  final bool fromCalendar;

  const FeedPostFormPage({
    super.key,
    this.post,
    this.initialScheduledAt,
    this.fromCalendar = false,
  });

  @override
  State<FeedPostFormPage> createState() => _FeedPostFormPageState();
}

class _FeedPostFormPageState extends State<FeedPostFormPage> {
  late final FeedFormattedTextController _textController;
  late final TextEditingController _captionShareController;
  late List<FeedMediaEntity> _media;
  late FeedInteractionSettings _settings;
  int? _townshipId;
  DateTime? _scheduledAt;

  // Izin audience dan daftar township dari server (hanya untuk kiriman baru lewat jalur sales).
  FeedAbilities? _abilities;
  String? _abilitiesError;
  List<FeedAudienceOption>? _townships;
  String? _townshipsError;
  FeedAudienceSelection _audience = const FeedAudienceSelection();
  FeedAudienceOption? _postedAs;

  /// Kiriman baru lewat jalur sales (`/submit`), bukan form moderator.
  bool get _salesPath => widget.post == null && !widget.fromCalendar;
  bool get _showAudience => _abilities?.setAudience == true;
  bool get _showPostAs => _abilities?.postAsOther == true;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logScreenView('marketing_feed_post_form');
    final post = widget.post;
    _textController = FeedFormattedTextController(text: post?.text ?? '')
      ..addListener(_onCaptionChanged);
    _captionShareController = TextEditingController(text: post?.captionShare ?? '');
    _media = post?.media ?? const [];
    _settings = post?.settings ?? const FeedInteractionSettings();
    _townshipId = post?.township?.id;
    _scheduledAt = post?.status == FeedPostStatus.scheduled
        ? post!.publishAt
        : (PermissionsHelper.canSetScheduleMarketingFeed
              ? widget.initialScheduledAt
              : null);
    if (_salesPath) _loadComposeOptions();
  }

  /// Izin (set_audience, post_as_other) dan daftar township dimuat bersamaan.
  Future<void> _loadComposeOptions() async {
    setState(() {
      _abilitiesError = null;
      _townshipsError = null;
    });
    final lookup = FeedAudienceLookup.instance;
    final abilities = await lookup.abilities();
    final townships = await lookup.townships();
    if (!mounted) return;
    setState(() {
      abilities.fold<void>((e) => _abilitiesError = e.message, (v) => _abilities = v);
      townships.fold<void>((e) => _townshipsError = e.message, (v) => _townships = v);
    });
  }

  /// Audience yang dipilih harus lengkap sebelum dikirim (sama dengan aturan server).
  String? _audienceError(FeedAudienceSelection a) {
    if (a.type == FeedAudienceType.team && a.salesTeamId == null) {
      return 'Pilih tim dulu.';
    }
    if (a.type == FeedAudienceType.subtree && a.subtrees.isEmpty && a.salesPersonId == null) {
      return 'Centang minimal satu root subtree.';
    }
    if (a.type == FeedAudienceType.user && a.users.isEmpty) {
      return 'Pilih minimal satu user.';
    }
    return null;
  }

  /// Target township dari `audience/townships`. Gagal dimuat = pesan error dengan tombol coba lagi.
  Widget _townshipPicker() {
    final list = _townships;
    if (list == null) {
      return _loadStatus(_townshipsError, _loadComposeOptions);
    }
    return FeedTownshipField(
      townshipId: _townshipId,
      onChanged: (id) => setState(() {
        _townshipId = id;
        // Ganti township: pilihan subtree direset. Tipe lama (tim/user) tidak bisa dipilih lagi, jadi kembali ke Semua.
        _audience = FeedAudienceSelection(
          type: _audience.type.isLegacy ? FeedAudienceType.all : _audience.type,
        );
      }),
      townships: [for (final t in list) (id: t.id, name: t.name)],
    );
  }

  Widget _loadStatus(String? error, VoidCallback retry) {
    if (error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error, style: const TextStyle(fontSize: 12.5, color: Color(redColor))),
          TextButton(onPressed: retry, child: const Text('Coba lagi')),
        ],
      );
    }
    return const Padding(
      padding: EdgeInsets.all(8),
      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
    );
  }

  void _onCaptionChanged() => setState(() {});

  @override
  void dispose() {
    _textController.removeListener(_onCaptionChanged);
    _textController.dispose();
    _captionShareController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _save(bool asDraft) {
    final text = _textController.text.trim();
    if (text.isEmpty && _media.isEmpty)
      return _showMessage('Isi caption atau tambahkan media dulu.');
    final mediaError = validateFeedMediaFiles(_media);
    if (mediaError != null) return _showMessage(mediaError);
    final scheduledAt = _scheduledAt;
    if (!asDraft &&
        scheduledAt != null &&
        !scheduledAt.isAfter(AppTime.now())) {
      return _showMessage('Pilih waktu tayang yang akan datang.');
    }
    AnalyticsService.logEvent(
      asDraft ? 'marketing_feed_post_draft' : 'marketing_feed_post_submit',
    );

    final cubit = context.read<FeedComposeCubit>();
    if (_salesPath) {
      // Izin audience belum termuat: jangan kirim tanpa tahu apakah user boleh memilih audience.
      if (_abilities == null) {
        return _showMessage(
          _abilitiesError ?? 'Izin audience sedang dimuat, coba lagi sebentar.',
        );
      }
      // Audience dan posting atas nama hanya dikirim kalau pilihannya tampil (izin dari server).
      final audience = _showAudience ? _audience : null;
      if (audience != null) {
        final audienceError = _audienceError(audience);
        if (audienceError != null) return _showMessage(audienceError);
      }
      // Kiriman baru: jalur sales. Township dan jadwal hanya dikirim kalau user punya permission-nya.
      cubit.shareMoment(
        ShareFeedMomentParams(
          text: text,
          captionShare: _captionShareController.text.trim(),
          media: _media,
          townshipId: PermissionsHelper.canSetTownshipMarketingFeed
              ? _townshipId
              : null,
          settings: _settings,
          audience: audience,
          postedAsUserId: _showPostAs ? _postedAs?.id : null,
          scheduledAt: !asDraft && PermissionsHelper.canSetScheduleMarketingFeed
              ? scheduledAt
              : null,
          asDraft: asDraft,
        ),
      );
      return;
    }

    cubit.savePost(
      SaveFeedPostParams(
        postId: widget.post?.id,
        type: FeedPostType.post,
        text: text,
        captionShare: _captionShareController.text.trim(),
        media: _media,
        townshipId: _townshipId,
        settings: _settings,
        scheduledAt: scheduledAt,
        asDraft: asDraft,
      ),
    );
  }

  /// Query tab Buat Konten: dari kalender, tanggal yang sedang dipilih ikut dibawa ke tab Polling / Link.
  Map<String, String> _calendarQuery() {
    if (!widget.fromCalendar) return const {};
    final at = _scheduledAt;
    return at == null
        ? {
            FeedCalendarRouteArgs.sourceKey:
                FeedCalendarRouteArgs.sourceCalendar,
          }
        : FeedCalendarRouteArgs.forSchedule(at);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.post == null;
    // Dari kalender = moderator menjadwalkan: target township dan waktu tayang selalu tampil.
    final canSetTownship =
        !isNew ||
        widget.fromCalendar ||
        PermissionsHelper.canSetTownshipMarketingFeed;
    // Jadwal tayang memakai permission SetSchedule (termasuk dari kalender).
    final canSetSchedule =
        !isNew || PermissionsHelper.canSetScheduleMarketingFeed;

    // Bisa langsung tayang = ApproveReject, SkipReview, atau sales memilih audience selain Semua.
    // Selain itu submit masuk antrean review.
    final canPublishDirect =
        widget.fromCalendar ||
        PermissionsHelper.canApproveMarketingFeed ||
        PermissionsHelper.canSkipReviewMarketingFeed ||
        (_salesPath && _showAudience && _audience.publishesDirect);
    final primaryLabel = !canPublishDirect
        ? 'Kirim ke Review'
        : _scheduledAt != null
        ? 'Jadwalkan'
        : 'Publikasikan';

    // Tombol B / I: membungkus teks yang diblok dengan penanda format (tanpa perlu tahu sintaksnya).
    Widget captionTool(
      String label,
      bool active,
      VoidCallback onTap,
      TextStyle style,
    ) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? Theme.of(context).colorScheme.primary.withOpacity(0.18)
                : const Color(grey10Color),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: style),
        ),
      );
    }

    return FeedModeratorFormScaffold(
      title: isNew ? 'Post Baru' : 'Edit Post',
      primaryLabel: primaryLabel,
      onSave: _save,
      children: [
         if (_salesPath && _showPostAs) ...[
          const SizedBox(height: 12),
          FeedPostAsPicker(
            value: _postedAs,
            onChanged: (u) => setState(() => _postedAs = u),
          ),
        const SizedBox(height: 8),
        ],
        if (isNew) ...[
          FeedCreateTabs(
            current: FeedCreateTab.postingan,
            query: _calendarQuery(),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const FeedFormLabel('Foto/Video'),
            Text(
              '${_media.length}/$_maxMedia file',
              style: const TextStyle(fontSize: 11, color: Color(grey2Color)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FeedMediaPickerGrid(
          media: _media,
          maxItems: _maxMedia,
          onChanged: (m) => setState(() => _media = m),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const FeedFormLabel('Caption'),
            Row(
              children: [
                captionTool(
                  'B',
                  _textController.isActive(bold: true),
                  _textController.toggleBold,
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(width: 6),
                captionTool(
                  'I',
                  _textController.isActive(bold: false),
                  _textController.toggleItalic,
                  const TextStyle(fontStyle: FontStyle.italic, fontSize: 15),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _textController,
          maxLines: 3,
          maxLength: _maxCaption,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          style: const TextStyle(fontSize: 13.5),
          decoration: feedInputDecoration(hintText: 'Tulis caption…'),
        ),
        if (canSetTownship) ...[
          const SizedBox(height: 12),
          const FeedFormLabel('Target Township'),
          const SizedBox(height: 8),
          _townshipPicker(),
        ],
        if (_salesPath && _showAudience) ...[
          const SizedBox(height: 12),
          const FeedFormLabel('Audience'),
          const SizedBox(height: 8),
          FeedAudiencePicker(
            value: _audience,
            townshipId: _townshipId,
            onChanged: (a) => setState(() => _audience = a),
          ),
        ],
    
        if (_salesPath && _abilitiesError != null) ...[
          const SizedBox(height: 8),
          Text(
            _abilitiesError!,
            style: const TextStyle(fontSize: 12.5, color: Color(redColor)),
          ),
        ],
        const SizedBox(height: 12),
        FeedCaptionShareField(controller: _captionShareController),
        const SizedBox(height: 12),
        const FeedFormLabel('Pengaturan Interaksi'),
        const SizedBox(height: 8),
        FeedInteractionSettingsCard(
          settings: _settings,
          onChanged: (s) => setState(() => _settings = s),
        ),
        if (canSetSchedule) ...[
          const SizedBox(height: 12),
          const FeedFormLabel('Waktu Publish'),
          const SizedBox(height: 8),
          FeedScheduleField(
            scheduledAt: _scheduledAt,
            onChanged: (at) => setState(() => _scheduledAt = at),
          ),
        ],
      ],
    );
  }
}
