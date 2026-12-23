import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/network/api_constants.dart';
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
import 'package:progress_group/features/marketing-feed/presentation/widgets/feed_section.dart';

/// Batas backend: maks 6 opsi, tiap opsi maks 100 karakter, pertanyaan maks 500 karakter.
const _maxOptions = 6;
/// Batas media poll dari /settings (MAX_MEDIA_POLL). 0 kalau setting belum dimuat.
int get _maxMedia => ApiConstants.maxMediaPoll ?? 0;

/// Moderator: buat/edit poll — gambar opsional, pertanyaan, opsi jawaban, single/multi, target township,
/// interaksi, waktu tayang. [post] diisi = edit draft/terjadwal. Pop `true` kalau tersimpan.
class FeedPollFormPage extends StatefulWidget {
  final FeedPostEntity? post;

  /// Tanggal tayang awal dari Kalender Jadwal (null = tidak dari kalender).
  final DateTime? initialScheduledAt;

  /// Dibuka dari Kalender Jadwal (dipakai untuk membawa tanggal saat pindah tab Buat Konten).
  final bool fromCalendar;

  const FeedPollFormPage({
    super.key,
    this.post,
    this.initialScheduledAt,
    this.fromCalendar = false,
  });

  @override
  State<FeedPollFormPage> createState() => _FeedPollFormPageState();
}

class _FeedPollFormPageState extends State<FeedPollFormPage> {
  late final TextEditingController _questionController;
  late final TextEditingController _captionShareController;

  // Posting atas nama hanya untuk jalur sales (kiriman baru). Izin dari server: post_as_other.
  FeedAbilities? _abilities;
  FeedAudienceOption? _postedAs;
  FeedAudienceSelection _audience = const FeedAudienceSelection();
  bool get _salesPath => widget.post == null && !widget.fromCalendar;
  final _newAnswerController = TextEditingController();
  final _newAnswerFocus = FocusNode();
  late final List<TextEditingController> _answerControllers;
  List<FeedMediaEntity> _media = const [];
  late bool _multiple;
  late FeedInteractionSettings _settings;
  int? _townshipId;
  DateTime? _scheduledAt;

  @override
  void initState() {
    super.initState();
    AnalyticsService.logScreenView('marketing_feed_poll_form');
    final post = widget.post;
    final poll = post?.poll;
    _questionController = TextEditingController(text: post?.plainText ?? '');
    _captionShareController = TextEditingController(text: post?.captionShare ?? '');
    if (_salesPath) _loadAbilities();
    _answerControllers = (poll?.options.map((o) => o.label) ?? const ['', ''])
        .map((label) => TextEditingController(text: label))
        .toList();
    // Media poll dikirim API di media[] post (lihat FeedPollBox dan FeedMediaCarousel).
    _media = List<FeedMediaEntity>.of(post?.media ?? const []);
    _multiple = poll?.isMultiple ?? true;
    _settings =
        post?.settings ?? const FeedInteractionSettings(allowDislike: false);
    _townshipId = post?.township?.id;
    _scheduledAt = post?.status == FeedPostStatus.scheduled
        ? post!.publishAt
        : (PermissionsHelper.canSetScheduleMarketingFeed
              ? widget.initialScheduledAt
              : null);
  }

  @override
  void dispose() {
    _questionController.dispose();
    _captionShareController.dispose();
    _newAnswerController.dispose();
    _newAnswerFocus.dispose();
    for (final c in _answerControllers) {
      c.dispose();
    }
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

  void _addAnswer() {
    final text = _newAnswerController.text.trim();
    if (text.isEmpty || _answerControllers.length >= _maxOptions) return;
    setState(() => _answerControllers.add(TextEditingController(text: text)));
    _newAnswerController.clear();
    _newAnswerFocus.requestFocus();
  }

  void _removeAnswer(int index) {
    final controller = _answerControllers[index];
    setState(() => _answerControllers.removeAt(index));
    controller.dispose();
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
    final question = _questionController.text.trim();
    final answers = [
      ..._answerControllers.map((c) => c.text.trim()),
      _newAnswerController.text.trim(),
    ].where((a) => a.isNotEmpty).toList();
    if (question.isEmpty) return _showMessage('Tulis pertanyaan poll.');
    if (answers.length < 2) return _showMessage('Isi minimal 2 jawaban.');
    if (answers.length > _maxOptions)
      return _showMessage('Maksimal $_maxOptions jawaban.');
    final media = _media;
    final mediaError = validateFeedMediaFiles(media);
    if (mediaError != null) return _showMessage(mediaError);
    final scheduledAt = _scheduledAt;
    if (!asDraft &&
        scheduledAt != null &&
        !scheduledAt.isAfter(AppTime.now())) {
      return _showMessage('Pilih waktu tayang yang akan datang.');
    }
    AnalyticsService.logEvent(
      asDraft ? 'marketing_feed_poll_draft' : 'marketing_feed_poll_submit',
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
          type: FeedPostType.poll,
          text: question,
          media: media,
          pollOptions: answers,
          pollMultiple: _multiple,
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
        type: FeedPostType.poll,
        text: question,
        media: media,
        pollOptions: answers,
        pollMultiple: _multiple,
        captionShare: _captionShareController.text.trim(),
        townshipId: _townshipId,
        settings: _settings,
        scheduledAt: scheduledAt,
        asDraft: asDraft,
      ),
    );
  }

  /// Query tab Buat Konten: dari kalender, tanggal yang sedang dipilih ikut dibawa ke tab Postingan / Link.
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
    // Bisa langsung tayang = ApproveReject, SkipReview, atau sales memilih audience selain Semua.
    // Selain itu submit masuk antrean review.
    final canPublishDirect =
        widget.fromCalendar ||
        PermissionsHelper.canApproveMarketingFeed ||
        PermissionsHelper.canSkipReviewMarketingFeed ||
        (_salesPath && _showAudience && _audience.publishesDirect);
    return FeedModeratorFormScaffold(
      title: widget.post == null ? 'Poll Baru' : 'Edit Poll',
      primaryLabel: !canPublishDirect
          ? 'Kirim ke Review'
          : _scheduledAt != null
          ? 'Jadwalkan'
          : 'Publikasikan Poll',
      onSave: _save,
      children: [
        if (_salesPath && _abilities?.postAsOther == true) ...[
          const FeedFormLabel('Posting atas nama'),
          const SizedBox(height: 8),
          FeedPostAsPicker(
            value: _postedAs,
            onChanged: (u) => setState(() => _postedAs = u),
          ),
          const SizedBox(height: 16),
        ],
        if (widget.post == null) ...[
          FeedCreateTabs(
            current: FeedCreateTab.polling,
            query: _calendarQuery(),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const FeedFormLabel('Foto/Video (opsional)'),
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
        const SizedBox(height: 12),
        const FeedFormLabel('Pertanyaan'),
        const SizedBox(height: 8),
        TextField(
          controller: _questionController,
          maxLines: 2,
          maxLength: 500,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          style: const TextStyle(fontSize: 13.5),
          decoration: feedInputDecoration(
            hintText: 'Mis. Objection apa yang paling sering kamu temui?',
          ),
        ),
        const SizedBox(height: 12),
        const FeedFormLabel('Jawaban'),
        const SizedBox(height: 8),
        ..._buildAnswers(),
        const SizedBox(height: 6),
        FeedCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bisa pilih lebih dari satu',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Multiple answer poll',
                      style: TextStyle(fontSize: 12, color: Color(grey2Color)),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _multiple,
                onChanged: (v) => setState(() => _multiple = v),
                activeTrackColor: const Color(primaryColor),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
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

  List<Widget> _buildAnswers() {
    return [
      for (var i = 0; i < _answerControllers.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _answerControllers[i],
                  maxLength: 100,
                  buildCounter:
                      (
                        _, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) => null,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: feedInputDecoration(hintText: 'Jawaban ${i + 1}'),
                ),
              ),
              IconButton(
                tooltip: 'Hapus jawaban',
                icon: const Icon(Icons.close, color: Color(grey2Color)),
                onPressed: () => _removeAnswer(i),
              ),
            ],
          ),
        ),
      if (_answerControllers.length < _maxOptions)
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newAnswerController,
                focusNode: _newAnswerFocus,
                maxLength: 100,
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                style: const TextStyle(fontSize: 13.5),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addAnswer(),
                decoration: feedInputDecoration(
                  hintText: 'Tambah opsi jawaban...',
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tambah jawaban',
              icon: const Icon(Icons.add, color: Color(primaryColor)),
              onPressed: _addAnswer,
            ),
          ],
        ),
    ];
  }
}
