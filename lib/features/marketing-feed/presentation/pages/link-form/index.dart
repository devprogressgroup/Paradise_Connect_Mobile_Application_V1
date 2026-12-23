import 'dart:async';

import 'package:flutter/material.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/core/services/analytics_service.dart';
import 'package:progress_group/core/utils/helpers/app_time.dart';
import 'package:progress_group/core/utils/helpers/permissions_helper.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_post_entity.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/save_feed_post_params.dart';
import 'package:progress_group/features/marketing-feed/presentation/pages/calendar/calendar_route_args.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_compose/feed_compose_cubit.dart';
import 'package:progress_group/features/marketing-feed/domain/entities/feed_audience_entity.dart';
import 'package:progress_group/features/marketing-feed/presentation/state/feed_audience/feed_audience_lookup.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_audience_picker.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_compose_fields.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_create_tabs.dart';
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_moderator_form_scaffold.dart';

/// Moderator: buat/edit link YouTube / website — platform, URL, channel/situs, judul, deskripsi,
/// thumbnail opsional (link YouTube tanpa thumbnail memakai thumbnail YouTube dari backend), target
/// township, interaksi, waktu tayang. [post] diisi = edit draft/terjadwal. Pop `true` kalau tersimpan.
class FeedLinkFormPage extends StatefulWidget {
  final FeedPostEntity? post;

  /// Tanggal tayang awal dari Kalender Jadwal (null = tidak dari kalender).
  final DateTime? initialScheduledAt;

  /// Dibuka dari Kalender Jadwal (dipakai untuk membawa tanggal saat pindah tab Buat Konten).
  final bool fromCalendar;

  const FeedLinkFormPage({
    super.key,
    this.post,
    this.initialScheduledAt,
    this.fromCalendar = false,
  });

  @override
  State<FeedLinkFormPage> createState() => _FeedLinkFormPageState();
}

/// Platform dari URL (sama dengan backend MarketingFeedService::detectPlatform). Tidak dipilih manual.
String detectLinkPlatform(String url) {
  final u = url.toLowerCase();
  if (RegExp(r'(^|[/.])(youtube\.com|youtu\.be)(/|$)').hasMatch(u))
    return 'youtube';
  if (RegExp(r'(^|[/.])instagram\.com(/|$)').hasMatch(u)) return 'instagram';
  if (RegExp(r'(^|[/.])(facebook\.com|fb\.watch|fb\.me)(/|$)').hasMatch(u))
    return 'facebook';
  if (RegExp(r'(^|[/.])tiktok\.com(/|$)').hasMatch(u)) return 'tiktok';
  return 'web';
}

String linkPlatformLabel(String platform) => switch (platform) {
  'youtube' => 'YouTube',
  'instagram' => 'Instagram',
  'facebook' => 'Facebook',
  'tiktok' => 'TikTok',
  _ => 'Website / Artikel',
};

class _FeedLinkFormPageState extends State<FeedLinkFormPage> {
  Timer? _metaTimer;
  late final TextEditingController _urlController;
  late final TextEditingController _channelController;
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _captionShareController;
  late String _platform;
  FeedMediaEntity? _thumbnail;

  // Posting atas nama hanya untuk jalur sales (kiriman baru). Izin dari server: post_as_other.
  FeedAbilities? _abilities;
  FeedAudienceOption? _postedAs;
  FeedAudienceSelection _audience = const FeedAudienceSelection();
  bool get _salesPath => widget.post == null && !widget.fromCalendar;
  late FeedInteractionSettings _settings;
  int? _townshipId;
  DateTime? _scheduledAt;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logScreenView('marketing_feed_link_form');
    final post = widget.post;
    final link = post?.link;
    _urlController = TextEditingController(text: link?.url ?? '');
    _platform = detectLinkPlatform(_urlController.text);
    _urlController.addListener(_onUrlChanged);
    _channelController = TextEditingController(text: link?.channel ?? '');
    _titleController = TextEditingController(text: link?.title ?? '');
    _descController = TextEditingController(text: link?.description ?? '');
    _captionShareController = TextEditingController(text: post?.captionShare ?? '');
    if (_salesPath) _loadAbilities();
    // Hanya thumbnail hasil upload (punya id). Thumbnail YouTube otomatis dari backend (id null) diabaikan.
    final uploaded = post?.media.where((m) => m.id != null);
    _thumbnail = (uploaded?.isNotEmpty ?? false) ? uploaded!.first : null;
    // Default prototype: link tanpa dislike & komentar.
    _settings =
        post?.settings ??
        const FeedInteractionSettings(
          allowDislike: false,
          allowComment: false,
          allowReply: false,
        );
    _townshipId = post?.township?.id;
    _scheduledAt = post?.status == FeedPostStatus.scheduled
        ? post!.publishAt
        : (PermissionsHelper.canSetScheduleMarketingFeed
              ? widget.initialScheduledAt
              : null);
  }

  @override
  void dispose() {
    _metaTimer?.cancel();
    _urlController.dispose();
    _channelController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _captionShareController.dispose();
    super.dispose();
  }

  Future<void> _loadAbilities() async {
    final r = await FeedAudienceLookup.instance.abilities();
    if (!mounted) return;
    setState(() {
      r.fold<void>((e) => _abilities = null, (v) => _abilities = v);
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _isValidUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool get _showAudience => _abilities?.setAudience == true;

  /// Audience yang dipilih harus lengkap sebelum dikirim (sama dengan aturan server).
  String? _audienceError(FeedAudienceSelection a) {
    if (a.type == FeedAudienceType.subtree && a.subtrees.isEmpty && a.salesPersonId == null) {
      return 'Centang minimal satu root subtree.';
    }
    return null;
  }

  void _save(bool asDraft) {
    final url = _urlController.text.trim();
    final title = _titleController.text.trim();
    // Draft boleh belum lengkap; yang tayang/terjadwal wajib URL valid + judul (dicek ulang di backend).
    if (!asDraft) {
      if (url.isEmpty || title.isEmpty)
        return _showMessage('Isi URL dan judul link dulu.');
      if (!_isValidUrl(url))
        return _showMessage(
          'URL link tidak valid (harus diawali http:// atau https://).',
        );
    } else if (url.isEmpty && title.isEmpty) {
      return _showMessage('Isi URL atau judul link dulu.');
    }
    final thumbnail = _thumbnail;
    final media = [if (thumbnail != null) thumbnail];
    final mediaError = validateFeedMediaFiles(media);
    if (mediaError != null) return _showMessage(mediaError);
    final scheduledAt = _scheduledAt;
    if (!asDraft &&
        scheduledAt != null &&
        !scheduledAt.isAfter(AppTime.now())) {
      return _showMessage('Pilih waktu tayang yang akan datang.');
    }
    AnalyticsService.logEvent(
      asDraft ? 'marketing_feed_link_draft' : 'marketing_feed_link_submit',
    );
    // Kiriman baru (jalur sales): audience dan posting atas nama lewat /submit, sama seperti post.
    if (_salesPath) {
      if (_abilities == null) {
        return _showMessage('Izin audience sedang dimuat, coba lagi sebentar.');
      }
      final audience = _showAudience ? _audience : null;
      if (audience != null) {
        final audienceError = _audienceError(audience);
        if (audienceError != null) return _showMessage(audienceError);
      }
      context.read<FeedComposeCubit>().shareMoment(
        ShareFeedMomentParams(
          type: FeedPostType.link,
          text: '',
          media: media,
          linkUrl: url,
          linkChannel: _channelController.text.trim(),
          linkTitle: title,
          linkDescription: _descController.text.trim(),
          captionShare: _captionShareController.text.trim(),
          townshipId: PermissionsHelper.canSetTownshipMarketingFeed
              ? _townshipId
              : null,
          settings: _settings,
          audience: audience,
          postedAsUserId: _abilities?.postAsOther == true ? _postedAs?.id : null,
          scheduledAt: !asDraft && PermissionsHelper.canSetScheduleMarketingFeed
              ? scheduledAt
              : null,
          asDraft: asDraft,
        ),
      );
      return;
    }
    context.read<FeedComposeCubit>().savePost(
      SaveFeedPostParams(
        postId: widget.post?.id,
        type: FeedPostType.link,
        media: media,
        linkPlatform: _platform,
        linkUrl: url,
        linkChannel: _channelController.text.trim(),
        linkTitle: title,
        linkDescription: _descController.text.trim(),
        captionShare: _captionShareController.text.trim(),
        townshipId: _townshipId,
        settings: _settings,
        scheduledAt: scheduledAt,
        asDraft: asDraft,
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeedFormLabel(label),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          keyboardType: keyboardType,
          autocorrect: keyboardType != TextInputType.url,
          style: const TextStyle(fontSize: 13.5),
          onChanged: (_) => setState(() {}),
          decoration: feedInputDecoration(hintText: hint),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Platform mengikuti URL yang diketik. Setelah berhenti mengetik, judul dan deskripsi diisi dari URL (kalau masih kosong).
  void _onUrlChanged() {
    final p = detectLinkPlatform(_urlController.text);
    if (p != _platform) setState(() => _platform = p);
    _metaTimer?.cancel();
    _metaTimer = Timer(const Duration(milliseconds: 700), _autoFillFromUrl);
  }

  /// Isi judul dan deskripsi dari metadata URL. Kolom yang sudah diisi user tidak ditimpa.
  Future<void> _autoFillFromUrl() async {
    final url = _urlController.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) return;

    final meta = await context.read<FeedComposeCubit>().fetchLinkMeta(url);
    // URL sudah berubah selama menunggu: hasil ini tidak dipakai.
    if (!mounted || meta == null || url != _urlController.text.trim()) return;

    final title = (meta['title'] as String?)?.trim() ?? '';
    final desc = (meta['desc'] as String?)?.trim() ?? '';
    setState(() {
      if (_titleController.text.trim().isEmpty && title.isNotEmpty) {
        _titleController.text = title;
      }
      if (_descController.text.trim().isEmpty && desc.isNotEmpty) {
        _descController.text = desc;
      }
    });
  }

  /// Query tab Buat Konten: dari kalender, tanggal yang sedang dipilih ikut dibawa ke tab Postingan / Polling.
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
    final youtube = _platform == 'youtube';
    // Bisa langsung tayang = ApproveReject, SkipReview, atau sales memilih audience selain Semua.
    // Selain itu submit masuk antrean review.
    final canPublishDirect =
        widget.fromCalendar ||
        PermissionsHelper.canApproveMarketingFeed ||
        PermissionsHelper.canSkipReviewMarketingFeed ||
        (_salesPath && _showAudience && _audience.publishesDirect);
    return FeedModeratorFormScaffold(
      title: widget.post == null ? 'Link Baru' : 'Edit Link',
      primaryLabel: !canPublishDirect
          ? 'Kirim ke Review'
          : _scheduledAt != null
          ? 'Jadwalkan'
          : 'Publikasikan',
      onSave: _save,
      children: [
        if (_salesPath && _abilities?.postAsOther == true) ...[
          FeedPostAsPicker(
            value: _postedAs,
            onChanged: (u) => setState(() => _postedAs = u),
          ),
          const SizedBox(height: 16),
        ],
        if (widget.post == null) ...[
          FeedCreateTabs(current: FeedCreateTab.link, query: _calendarQuery()),
          const SizedBox(height: 16),
        ],
        const FeedFormLabel('Platform'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(grey10Color),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${linkPlatformLabel(_platform)} (otomatis dari URL)',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 12),
        _field(
          'URL',
          _urlController,
          hint: youtube ? 'https://youtube.com/watch?v=…' : 'https://…',
          maxLength: 1000,
          keyboardType: TextInputType.url,
        ),
        _field(
          'Nama channel / situs',
          _channelController,
          hint: youtube
              ? 'Mis. Progress Group Official'
              : 'Mis. paradise.co.id',
          maxLength: 150,
        ),
        _field(
          'Judul',
          _titleController,
          hint: 'Judul yang tampil di kartu feed',
          maxLength: 200,
        ),
        _field(
          'Deskripsi singkat',
          _descController,
          hint: 'Opsional',
          maxLines: 2,
          maxLength: 500,
        ),
        FeedFormLabel(
          youtube
              ? 'Thumbnail (opsional, default thumbnail YouTube)'
              : 'Thumbnail (opsional)',
        ),
        const SizedBox(height: 8),
        FeedSingleImagePicker(
          image: _thumbnail,
          uploadLabel: 'Upload thumbnail',
          onChanged: (m) => setState(() => _thumbnail = m),
        ),
        const SizedBox(height: 12),
        const FeedFormLabel('Target Township'),
        const SizedBox(height: 8),
        FeedTownshipField(
          townshipId: _townshipId,
          onChanged: (id) => setState(() {
            _townshipId = id;
            // Ganti township: pilihan subtree direset. Tipe lama (tim/user) kembali ke Semua.
            _audience = FeedAudienceSelection(
              type: _audience.type.isLegacy ? FeedAudienceType.all : _audience.type,
            );
          }),
          townships: feedModeratorTownshipOptions,
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 12),
        FeedCaptionShareField(controller: _captionShareController),
        const SizedBox(height: 12),
        const FeedFormLabel('Pengaturan Interaksi'),
        const SizedBox(height: 8),
        FeedInteractionSettingsCard(
          settings: _settings,
          onChanged: (s) => setState(() => _settings = s),
        ),
        // Jadwal tayang memakai permission SetSchedule.
        if (PermissionsHelper.canSetScheduleMarketingFeed) ...[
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
