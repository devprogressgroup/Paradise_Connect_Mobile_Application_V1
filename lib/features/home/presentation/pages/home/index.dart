import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:progress_group/core/utils/widget/shimmer_loading.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:progress_group/core/constants/colors.dart';
import 'package:progress_group/core/constants/assets.dart';
import 'package:progress_group/core/utils/helpers/app_time.dart';
import 'package:progress_group/core/utils/helpers/date_helper.dart';
import 'package:progress_group/core/network/api_constants.dart';
import 'package:progress_group/core/utils/helpers/number_helper.dart';
import 'package:progress_group/features/attandance/domain/entities/attendance_approval_entity.dart';
import 'package:progress_group/features/attandance/presentation/state/attendance_approval/attendance_approval_cubit.dart';
import 'package:progress_group/features/attandance/presentation/state/attendance_approval/attendance_approval_state.dart';
import 'package:progress_group/features/attandance/presentation/state/attandance/attendance_bloc.dart';
import 'package:progress_group/features/attandance/presentation/state/attandance/attendance_event.dart';
import 'package:progress_group/features/home/presentation/state/report-whatsapp/report_bloc.dart';
import 'package:progress_group/features/home/presentation/state/report-whatsapp/report_event.dart';
import 'package:progress_group/features/home/presentation/state/report-whatsapp/report_state.dart';
import 'package:progress_group/features/home/presentation/state/prospect-status-summary/prospect_status_summary_bloc.dart';
import 'package:progress_group/features/home/presentation/state/prospect-status-summary/prospect_status_summary_event.dart';
import 'package:progress_group/features/home/presentation/state/prospect-status-summary/prospect_status_summary_state.dart';
import 'package:progress_group/features/home/presentation/state/sales-channel-summary/sales_channel_summary_bloc.dart';
import 'package:progress_group/features/home/presentation/state/sales-channel-summary/sales_channel_summary_event.dart';
import 'package:progress_group/features/home/presentation/state/sales-channel-summary/sales_channel_summary_state.dart';
import 'package:progress_group/features/auth/presentation/state/auth/auth_bloc.dart';
import 'package:progress_group/features/auth/presentation/state/auth/auth_event.dart';
import 'package:progress_group/features/auth/presentation/state/auth/auth_state.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_bloc.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_event.dart';
import 'package:progress_group/features/auth/presentation/state/profile/profile_state.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_bloc.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_event.dart';
import 'package:progress_group/features/contact/presentation/state/activity/activity_state.dart';
import 'package:progress_group/features/contact/domain/entities/contact/contact_entity.dart';
import 'package:progress_group/features/contact/data/arguments/contact_detail_args.dart';
import 'package:progress_group/features/contact/presentation/state/whatsapp_activity/whatsapp_unread_summary_bloc.dart';
import 'package:progress_group/features/contact/presentation/state/whatsapp_activity/whatsapp_unread_summary_event.dart';
import 'package:progress_group/features/contact/presentation/state/whatsapp_activity/whatsapp_unread_summary_state.dart';
import '../../../../../core/utils/widget/custom_header.dart';
import '../../../../../core/utils/widget/attendance_alerts_widget.dart';
import '../../../../../core/utils/widget/custom_filter_button.dart';
import '../../../../../core/utils/widget/error_dialog.dart';
import '../../../../../core/utils/route_observer.dart';
import '../../../../contact/data/models/dropdown/date_filter.dart';
import 'package:progress_group/core/services/analytics_service.dart';
import 'package:progress_group/features/playstore-banner/presentation/widgets/playstore_banner_popup.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with RouteAware {

  DateTime _chartEndDate = AppTime.now();
  DateTime _chartStartDate = AppTime.now().subtract(const Duration(days: 6));
  int day = 0;
  bool isCompleted = false;
  DateTime? _lastLoadTime;
  bool _prospectStatusExpanded = false;
  static const int _prospectStatusCollapsedCount = 5;
  String? _prospectDateLabel;
  String? _prospectStartDate;
  String? _prospectEndDate;
  bool _prospectFilterUserSet = false;

  bool _salesChannelExpanded = false;
  static const int _salesChannelCollapsedCount = 5;
  String? _salesChannelDateLabel;
  String? _salesChannelStartDate;
  String? _salesChannelEndDate;
  bool _salesChannelFilterUserSet = false;

  @override
  void initState() {
    super.initState();
    day = _chartEndDate.difference(_chartStartDate).inDays + 1;
    ApiConstants.settingsVersion.addListener(_onSettingsUpdated);
    _loadData(force: true);
  }

  void _applyDefaultDateRangePreset() {
    final defaultRange = DateHelper.resolveRangePreset(ApiConstants.prospectStatusDefaultRangePreset);
    if (defaultRange == null) return;
    final startStr = DateFormat('yyyy-MM-dd').format(defaultRange.start);
    final endStr = DateFormat('yyyy-MM-dd').format(defaultRange.end);
    if (!_prospectFilterUserSet) {
      _prospectStartDate = startStr;
      _prospectEndDate = endStr;
      _prospectDateLabel = defaultRange.label;
    }
    if (!_salesChannelFilterUserSet) {
      _salesChannelStartDate = startStr;
      _salesChannelEndDate = endStr;
      _salesChannelDateLabel = defaultRange.label;
    }
  }

  void _onSettingsUpdated() {
    if (!mounted) return;
    if (_prospectFilterUserSet && _salesChannelFilterUserSet) return;
    _loadData(force: true);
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
  void dispose() {
    ApiConstants.settingsVersion.removeListener(_onSettingsUpdated);
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    _loadData(force: true);
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(start: _chartStartDate, end: _chartEndDate),
    );

    if (picked != null) {
      final calculatedDays = picked.end.difference(picked.start).inDays + 1;
      
      if (calculatedDays < 2) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text("Peringatan"),
              content: const Text("Minimal pilih 2 hari untuk melihat laporan."),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK")),
              ],
            ),
          );
        }
        return;
      }

      if (calculatedDays > 7) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text("Peringatan"),
              content: const Text("Maksimal pilih 7 hari untuk melihat laporan."),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK")),
              ],
            ),
          );
        }
        return;
      }

      AnalyticsService.logEvent('home_select_date_range');
      setState(() {
        _chartStartDate = picked.start;
        _chartEndDate = picked.end;
        day = calculatedDays;
      });

      _loadData(force: true);
    }
  }

  Future<void> _loadData({bool force = false}) async {
    if (mounted) {
      setState(_applyDefaultDateRangePreset);
    } else {
      _applyDefaultDateRangePreset();
    }
    final now = AppTime.now();
    context.read<ProspectStatusSummaryBloc>().add(FetchProspectStatusSummaryEvent(startDate: _prospectStartDate, endDate: _prospectEndDate));
    context.read<SalesChannelSummaryBloc>().add(FetchSalesChannelsSummaryEvent(startDate: _salesChannelStartDate, endDate: _salesChannelEndDate));
    if (!force && _lastLoadTime != null && now.difference(_lastLoadTime!).inSeconds < 10) return;
    _lastLoadTime = now;
    context.read<AuthBloc>().add(FetchPermissionsEvent());

    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    context.read<ReportBloc>().add(GetVolumeReportEvent(
      startDate: DateFormat('yyyy-MM-dd').format(_chartStartDate),
      endDate: DateFormat('yyyy-MM-dd').format(_chartEndDate),
      groupBy: "Annual",
    ));

    context.read<ProfileBloc>().add(GetProfileEvent());
    context.read<WhatsappActivityBloc>().add(const FetchWhatsappUnreadSummaryEvent(0));
    context.read<AttendanceBloc>().add(FetchAttendanceDataEvent());

    final profileState = context.read<ProfileBloc>().state;
    final isSales = profileState is! ProfileLoaded || profileState.profile.salesPersonId != null;
    if (!isSales) return;

    final activityState = context.read<ActivityBloc>().state;
    if (force || activityState.status != ActivityStatus.loaded) {
      context.read<ActivityBloc>().add(
        FetchActivitiesEvent(
          followUpStartDate: todayStr,
          followUpEndDate: todayStr,
          isRefresh: true,
        ),
      );
    }

    final notifState = context.read<NotifActivityBloc>().state;
    if (force || notifState.status != ActivityStatus.loaded) {
      context.read<NotifActivityBloc>().add(const FetchActivitiesEvent(isRefresh: true));
    }

    final canManageApproval = profileState is ProfileLoaded && const ['General Manager', 'Sales Manager'].contains(profileState.profile.positionName);
    if (canManageApproval) {
      context.read<AttendanceApprovalCubit>().load(status: 'pending');
    }

    
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, curr) => curr is ImpersonationStopped,
      listener: (_, __) => _loadData(force: true),
      child: SafeArea(
      child: Column(
        children: [
          BlocBuilder<NotifActivityBloc, ActivityState>(
            builder: (context, notifState) {
              return BlocBuilder<WhatsappActivityBloc, WhatsappActivityState>(
                builder: (context, whatsappState) {
                  final hasUnseenNotif = notifState.activities.any((a) => !notifState.seenActivityIds.contains(a.activityId));
                  final hasUnreadWA = whatsappState.data.isNotEmpty;
                  final showBadge = hasUnseenNotif || hasUnreadWA;

                  return customHeader(
                    context,
                    'Report',
                    iconRight: Icons.menu,
                    iconRightOnTap: () {
                      AnalyticsService.logEvent('home_open_menu');
                      Scaffold.of(context).openDrawer();
                    },
                    iconLeft: Icons.notifications_none_rounded,
                    showBadgeLeft: showBadge,
                    iconLeftOnTap: () {
                      AnalyticsService.logEvent('home_open_notifications');
                      context.pushNamed('notif');
                    }
                  );
                },
              );
            },
          ),
          SizedBox(height: 16),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                AnalyticsService.logEvent('home_refresh_dashboard');
                await _loadData(force: true);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  const PlaystoreBannerPopup(),
                  RepaintBoundary(child: BlocBuilder<ProfileBloc, ProfileState>(
                    builder: (context, state) {
                      if (state is ProfileLoading) {
                        return buildDashboardTopShimmer();
                      }
                      final userName = state is ProfileLoaded ? state.profile.fullName : "User";
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Welcome back, $userName !", style: TextStyle(fontSize: 16, color: Color(grey2Color))),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: _selectDateRange,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                              decoration: BoxDecoration(
                                color: Color(grey10Color),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Image.asset(icCalendar, width: 22, height: 22),
                                  const SizedBox(width: 10),
                                  Text(
                                    "${DateHelper.formatDate(_chartStartDate)}  - ${DateHelper.formatDate(_chartEndDate)}",
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(grey2Color)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  )),
                   SizedBox(height: 12),
                    RepaintBoundary(child: _buildComingTask()),
                    SizedBox(height: 12),
                    RepaintBoundary(child: _buildProspectStatusSection()),
                    SizedBox(height: 12),
                    RepaintBoundary(child: _buildSalesChannelSection()),
                    SizedBox(height: 12),
                    Text("WhatsApp", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    SizedBox(height: 5),
                    RepaintBoundary(child: _buildWhatsAppChart()),
                    SizedBox(height:15),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildComingTask() {
    return BlocBuilder<ActivityBloc, ActivityState>(
      builder: (context, state) {
        return BlocBuilder<AttendanceApprovalCubit, AttendanceApprovalState>(
          builder: (context, approvalState) {
            final rawActivities = state.activities;

            if (state.status == ActivityStatus.loading && rawActivities.isEmpty) {
              return buildHomeTaskShimmer();
            }

            final activities = rawActivities
                .where((a) => a.statusFollow != 1)
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

            
            final homeProfileState = context.read<ProfileBloc>().state;
            final canManageApproval = homeProfileState is ProfileLoaded &&
                const ['General Manager', 'Sales Manager']
                    .contains(homeProfileState.profile.positionName);
            final pendingApprovals = canManageApproval && approvalState is AttendanceApprovalLoaded
                ? approvalState.logs.where((a) => a.isApprove != 1 && a.isReject != 1).toList()
                : <AttendanceApprovalEntity>[];

        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Upcoming Task",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                GestureDetector(
                  onTap: () {
                    AnalyticsService.logEvent('home_see_all_tasks');
                    context.pushNamed("taskHome");
                  },
                  child: Text(
                    "See All",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(primaryColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Color(whiteColor),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Color(greyShade500).withValues(alpha: 0.2),
                    spreadRadius: 2,
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const AttendanceAlertsWidget(),
                  if (activities.isNotEmpty)
                    ...activities.asMap().entries.map((entry) {
                      final index = entry.key;
                      final activity = entry.value;
                      final isCompleted = activity.statusFollow == 1;
                      final type = activity.activityType.toLowerCase();
                      final isWhatsApp = type.contains('whatsapp');
                      final isCall = type.contains('call');
                      final isMeeting = type.contains('meeting');
                      final isVisit = type.contains('visit');
                      final isReminder = type.contains('reminder');
                      final isTask = type.contains('task');
                      final isLast = index == activities.length - 1 && pendingApprovals.isEmpty;

                      return GestureDetector(
                        onTap: () async {
                          AnalyticsService.logEvent('home_open_task_item');
                          if (isCompleted) {
                            await context.pushNamed(
                              'detailContact',
                              extra: ContactDetailArgs(
                                dataContact: ContactEntity(
                                  contactId: activity.contactId,
                                  fullName: activity.contactName,
                                ),
                                dataActivity: activity,
                                initialTab: 0,
                              ),
                            );
                          } else {
                            int page = 6;
                            String namePage = "Update Status Prospect";
                            if (isCall)           { page = 0; namePage = "Call"; }
                            else if (isWhatsApp)  { page = 1; namePage = "WhatsApp"; }
                            else if (isMeeting)   { page = 2; namePage = "Meeting"; }
                            else if (isReminder)  { page = 3; namePage = "Reminder"; }
                            else if (isTask)      { page = 3; namePage = "Task"; }
                            else if (isVisit)     { page = 4; namePage = "Visit"; }

                            await context.pushNamed(
                              'addContact',
                              extra: ContactDetailArgs(
                                page: page,
                                namePage: namePage,
                                dataActivity: activity,
                                buttonLabel: 'Complete',
                                dataContact: ContactEntity(
                                  contactId: activity.contactId,
                                  fullName: activity.contactName,
                                ),
                              ),
                            );
                          }
                          if (context.mounted) _loadData();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Color(whiteColor),
                            borderRadius: isLast
                                ? const BorderRadius.vertical(bottom: Radius.circular(10))
                                : BorderRadius.zero,
                            border: isLast
                                ? null
                                : Border(bottom: BorderSide(color: Color(grey10Color), width: 1)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isCompleted
                                        ? Icons.check_circle
                                        : Icons.check_circle_outline_rounded,
                                    color: isCompleted ? Color(greenMaterialColor) : Color(primaryColor),
                                    size: 40,
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activity.activityType,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Color(blackColor),
                                          decoration: isCompleted ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                      Text(
                                        activity.contactName ?? '',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(grey2Color)),
                                      ),
                                      Text(
                                        activity.nextFollowUpDate != null
                                            ? DateHelper.formatToIndonesian(DateTime.parse(activity.nextFollowUpDate!))
                                            : "No follow-up date",
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(grey2Color)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              isWhatsApp? Image.asset(icContactDetailWA, width: 30): isMeeting? Image.asset(icContactDetailMeeting, width: 30): isVisit? Image.asset(icContactDetailVisit, width: 30): Icon(isCall ? Icons.phone_outlined : Icons.event_note_outlined,color: Color(primaryColor),size: 30,),
                            ],
                          ),
                        ),
                      );
                    }),

                  
                  ...pendingApprovals.asMap().entries.map((entry) {
                    final index = entry.key;
                    final approval = entry.value;
                    final isLastItem = activities.isEmpty
                        ? index == pendingApprovals.length - 1
                        : false;
                    final dt = DateTime.tryParse(approval.attendanceDatetime ?? '');
                    return GestureDetector(
                      onTap: () async {
                        AnalyticsService.logEvent('home_open_pending_approval');
                        await context.pushNamed('approval');
                        if (context.mounted) _loadData(force: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Color(whiteColor),
                          borderRadius: isLastItem
                              ? const BorderRadius.vertical(bottom: Radius.circular(10))
                              : BorderRadius.zero,
                          border: isLastItem
                              ? null
                              : Border(bottom: BorderSide(color: Color(grey10Color), width: 1)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.how_to_reg_outlined, color: Color(primaryColor), size: 40),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      approval.flagLabel ?? 'Approval',
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(blackColor)),
                                    ),
                                    Text(
                                      approval.fullName ?? '-',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(grey2Color)),
                                    ),
                                    if (dt != null)
                                      Text(
                                        DateHelper.formatDate(dt),
                                        style: TextStyle(fontSize: 12, color: Color(grey2Color)),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Color(orangeAccentColor).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Color(orangeAccentColor).withValues(alpha: 0.4)),
                              ),
                              child: const Text('Pending', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(orangeAccentColor))),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        );
          },
        );
      },
    );
  }

  Widget _buildProspectStatusSection() {
    return BlocConsumer<ProspectStatusSummaryBloc, ProspectStatusSummaryState>(
      listenWhen: (prev, curr) => curr.status == ProspectStatusSummaryStatus.error && prev.status != ProspectStatusSummaryStatus.error,
      listener: (context, state) {
        showErrorDialog(context, state.errorMessage ?? 'Gagal memuat prospect status');
      },
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (state.status == ProspectStatusSummaryStatus.loading)
              buildLogHeaderShimmer()
            else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Prospect Status",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                 CustomFilterButton(
              label: _prospectDateLabel ?? 'Date',
              isSelected: _prospectStartDate != null,
              onTap: () async {
                AnalyticsService.logEvent('home_filter_prospect_by_date');
                final result = await context.pushNamed<DateFilterResult>(
                  'dateFilter',
                  extra: {
                    'label': _prospectDateLabel,
                    'startDate': _prospectStartDate,
                    'endDate': _prospectEndDate,
                    'isSingleSelect': true,
                  },
                );
                if (result != null) {
                  if (result.isClear) {
                    setState(() {
                      _prospectFilterUserSet = true;
                      _prospectDateLabel = null;
                      _prospectStartDate = null;
                      _prospectEndDate = null;
                    });
                    if (context.mounted) {
                      context.read<ProspectStatusSummaryBloc>().add(FetchProspectStatusSummaryEvent());
                    }
                  } else {
                    setState(() {
                      _prospectFilterUserSet = true;
                      _prospectDateLabel = result.label;
                      _prospectStartDate = result.startDate;
                      _prospectEndDate = result.endDate;
                    });
                    if (context.mounted) {
                      context.read<ProspectStatusSummaryBloc>().add(
                        FetchProspectStatusSummaryEvent(startDate: result.startDate, endDate: result.endDate),
                      );
                    }
                  }
                }
              },
            ),
                if (state.status == ProspectStatusSummaryStatus.error)
                  GestureDetector(
                    onTap: () {
                      AnalyticsService.logEvent('home_retry_prospect_status');
                      context.read<ProspectStatusSummaryBloc>().add(
                        FetchProspectStatusSummaryEvent(startDate: _prospectStartDate, endDate: _prospectEndDate),
                      );
                    },
                    child: Text(
                      "Retry",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(primaryColor)),
                    ),
                  ),

              ],
            ),
            if (state.summary != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Total: ${NumberHelper.thousands(state.summary!.statuses.fold<int>(0, (sum, item) => sum + item.totalContacts))} contacts',
                  style: TextStyle(fontSize: 12, color: Color(grey5Color)),
                ),
              ),
            const SizedBox(height: 8),
            if (state.status == ProspectStatusSummaryStatus.loading)
              buildProspectStatusShimmer()
            else if (state.summary != null) ...[
              Container(
                decoration: BoxDecoration(
                  color: Color(whiteColor),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: Color(greyShade500).withValues(alpha: 0.2), spreadRadius: 2, blurRadius: 5, offset: const Offset(0, 3))],
                ),
                child: Column(
                  children: [
                    ...() {
                      final allStatuses = state.summary!.statuses;
                      final visibleStatuses = _prospectStatusExpanded
                          ? allStatuses
                          : allStatuses.take(_prospectStatusCollapsedCount).toList();
                      return visibleStatuses.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final hasActivity = item.totalContacts > 0 ;
                        final isLastVisible = index == visibleStatuses.length - 1;
                        final showBottomBorder = !isLastVisible || allStatuses.length > _prospectStatusCollapsedCount;
                        return GestureDetector(
                          
                          onTap: () {
                            const dateFieldByGroup = {
                              'appt': 'appt',
                              'visit': 'visit',
                              'reserve': 'reserve',
                              'sp': 'sp',
                              'lost': 'lost',
                            };
                            final dateField = dateFieldByGroup[item.group];
                            context.go('/contact', extra: {
                              'statusIds': [item.prospectStatusId],
                              if (dateField == null) ...{
                                'startDate': _prospectStartDate,
                                'endDate': _prospectEndDate,
                              } else ...{
                                '${dateField}StartDate': _prospectStartDate,
                                '${dateField}EndDate': _prospectEndDate,
                              },
                            });
                          },
                          child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Color(whiteColor),
                            border: showBottomBorder
                                ? Border(bottom: BorderSide(color: Color(grey10Color), width: 1))
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                decoration: BoxDecoration(
                                  color:hasActivity ?Color(primaryColor): Color(grey10Color),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.statusValue,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: hasActivity ? Color(whiteColor) : Color(grey2Color),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.statusName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: hasActivity ? FontWeight.w600 : FontWeight.normal,
                                    color: Color(hasActivity ? blackColor : grey2Color),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  Icon(Icons.people_outline, size: 14, color: Color(grey2Color)),
                                  const SizedBox(width: 2),
                                  Text(
                                    NumberHelper.thousands(item.totalContacts),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(hasActivity ? blackColor : grey2Color)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        );
                      }).toList();
                    }(),
                    if (state.summary!.statuses.length > _prospectStatusCollapsedCount)
                      GestureDetector(
                        onTap: () {
                          AnalyticsService.logEvent('home_toggle_prospect_status_expand');
                          setState(() => _prospectStatusExpanded = !_prospectStatusExpanded);
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: const BoxDecoration(
                            borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _prospectStatusExpanded ? "Sembunyikan" : "Lihat semua",
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(primaryColor)),
                              ),
                              const SizedBox(width: 4),
                              AnimatedRotation(
                                turns: _prospectStatusExpanded ? 0.5 : 0,
                                duration: const Duration(milliseconds: 250),
                                child: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Color(primaryColor)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ] else
              buildProspectStatusShimmer(),
          ],
        );
      },
    );
  }

  Widget _buildSalesChannelSection() {
    return BlocConsumer<SalesChannelSummaryBloc, SalesChannelSummaryState>(
      listenWhen: (prev, curr) => curr.status == SalesChannelSummaryStatus.error && prev.status != SalesChannelSummaryStatus.error,
      listener: (context, state) {
        showErrorDialog(context, state.errorMessage ?? 'Gagal memuat sales channel');
      },
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (state.status == SalesChannelSummaryStatus.loading)
              buildLogHeaderShimmer()
            else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Sales Channel",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                 CustomFilterButton(
              label: _salesChannelDateLabel ?? 'Date',
              isSelected: _salesChannelStartDate != null,
              onTap: () async {
                AnalyticsService.logEvent('home_filter_sales_channel_by_date');
                final result = await context.pushNamed<DateFilterResult>(
                  'dateFilter',
                  extra: {
                    'label': _salesChannelDateLabel,
                    'startDate': _salesChannelStartDate,
                    'endDate': _salesChannelEndDate,
                    'isSingleSelect': true,
                  },
                );
                if (result != null) {
                  if (result.isClear) {
                    setState(() {
                      _salesChannelFilterUserSet = true;
                      _salesChannelDateLabel = null;
                      _salesChannelStartDate = null;
                      _salesChannelEndDate = null;
                    });
                    if (context.mounted) {
                      context.read<SalesChannelSummaryBloc>().add(FetchSalesChannelsSummaryEvent());
                    }
                  } else {
                    setState(() {
                      _salesChannelFilterUserSet = true;
                      _salesChannelDateLabel = result.label;
                      _salesChannelStartDate = result.startDate;
                      _salesChannelEndDate = result.endDate;
                    });
                    if (context.mounted) {
                      context.read<SalesChannelSummaryBloc>().add(
                        FetchSalesChannelsSummaryEvent(startDate: result.startDate, endDate: result.endDate),
                      );
                    }
                  }
                }
              },
            ),
                if (state.status == SalesChannelSummaryStatus.error)
                  GestureDetector(
                    onTap: () {
                      AnalyticsService.logEvent('home_retry_sales_channel');
                      context.read<SalesChannelSummaryBloc>().add(
                        FetchSalesChannelsSummaryEvent(startDate: _salesChannelStartDate, endDate: _salesChannelEndDate),
                      );
                    },
                    child: Text(
                      "Retry",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(primaryColor)),
                    ),
                  ),

              ],
            ),
            if (state.summary != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Total: ${NumberHelper.thousands(state.summary!.totalContacts)} contacts',
                  style: TextStyle(fontSize: 12, color: Color(grey5Color)),
                ),
              ),
            const SizedBox(height: 8),
            if (state.status == SalesChannelSummaryStatus.loading)
              buildProspectStatusShimmer()
            else if (state.summary != null) ...[
              Container(
                decoration: BoxDecoration(
                  color: Color(whiteColor),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [BoxShadow(color: Color(greyShade500).withValues(alpha: 0.2), spreadRadius: 2, blurRadius: 5, offset: const Offset(0, 3))],
                ),
                child: Column(
                  children: [
                    ...() {
                      final allChannels = state.summary!.channels;
                      final visibleChannels = _salesChannelExpanded
                          ? allChannels
                          : allChannels.take(_salesChannelCollapsedCount).toList();
                      return visibleChannels.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final hasActivity = item.totalContacts > 0 ;
                        final isLastVisible = index == visibleChannels.length - 1;
                        final showBottomBorder = !isLastVisible || allChannels.length > _salesChannelCollapsedCount;
                        return GestureDetector(

                          // onTap: () {
                          //   final now = AppTime.now();
                          //   final today = DateTime(now.year, now.month, now.day);
                          //   final fmt = DateFormat('yyyy-MM-dd');
                          //   final defaultStart = fmt.format(DateTime(today.year - 1, today.month, today.day));
                          //   final defaultEnd = fmt.format(today);
                          //   context.go('/contact', extra: {
                          //     'salesChannelIds': [item.salesChannelId],
                          //     'startDate': _salesChannelStartDate ?? defaultStart,
                          //     'endDate': _salesChannelEndDate ?? defaultEnd,
                          //   });
                          // },
                          onTap: () {
                            context.go('/contact', extra: {
                              'salesChannelIds': [item.salesChannelId],
                              'startDate': _salesChannelStartDate,
                              'endDate': _salesChannelEndDate,
                            });
                          },
                          child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Color(whiteColor),
                            border: showBottomBorder
                                ? Border(bottom: BorderSide(color: Color(grey10Color), width: 1))
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                decoration: BoxDecoration(
                                  color:hasActivity ?Color(primaryColor): Color(grey10Color),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.channelCode,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: hasActivity ? Color(whiteColor) : Color(grey2Color),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.channelName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: hasActivity ? FontWeight.w600 : FontWeight.normal,
                                    color: Color(hasActivity ? blackColor : grey2Color),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  Icon(Icons.people_outline, size: 14, color: Color(grey2Color)),
                                  const SizedBox(width: 2),
                                  Text(
                                    NumberHelper.thousands(item.totalContacts),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(hasActivity ? blackColor : grey2Color)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        );
                      }).toList();
                    }(),
                    if (state.summary!.channels.length > _salesChannelCollapsedCount)
                      GestureDetector(
                        onTap: () {
                          AnalyticsService.logEvent('home_toggle_sales_channel_expand');
                          setState(() => _salesChannelExpanded = !_salesChannelExpanded);
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: const BoxDecoration(
                            borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _salesChannelExpanded ? "Sembunyikan" : "Lihat semua",
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(primaryColor)),
                              ),
                              const SizedBox(width: 4),
                              AnimatedRotation(
                                turns: _salesChannelExpanded ? 0.5 : 0,
                                duration: const Duration(milliseconds: 250),
                                child: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Color(primaryColor)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ] else
              buildProspectStatusShimmer(),
          ],
        );
      },
    );
  }

  Widget _buildWhatsAppChart() {
    const double maxHeight = 110.0;
    String _formatYAxisLabel(double value) {
        if (value == 0) return "0";
        if (value >= 1000000) {
          double m = value / 1000000;
          return m == m.toInt() ? "${NumberHelper.thousands(m.toInt())}M" : "${m.toStringAsFixed(1)}M";
        }
        return NumberHelper.thousands(value.toInt());
      }
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Color(whiteColor),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: Color(greyShade500).withOpacity(0.2),
              spreadRadius: 2,
              blurRadius: 5,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BlocBuilder<ReportBloc, ReportState>(
            builder: (context, chartHeaderState) {
              if (chartHeaderState is ReportInitial || chartHeaderState is ReportLoading) {
                return buildDashboardChartHeaderShimmer();
              }
              
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Statistics",
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: Color(greyShade500)),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Chat Volume",
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        "${day} Days",
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          BlocBuilder<ReportBloc, ReportState>(
            builder: (context, state) {
            
              if (state is ReportInitial || state is ReportLoading) {
                return buildHomeChartShimmer();
              }
              if (state is ReportError) {
                return SizedBox(
                  height: 150,
                  child: Center(
                      child: Text(state.message, style: const TextStyle(color: Color(redAccentColor)))),
                );
              }
              if (state is ReportLoaded) {
                final reportData = state.report;
                List<String> labels = [];
                List<double> values = [];

                if (reportData.categories.isEmpty || reportData.series.isEmpty) {
                  
                  for (int i = 0; i < day; i++) {
                    DateTime date = _chartStartDate.add(Duration(days: i));
                    labels.add(DateFormat('dd/MM').format(date));
                    values.add(0.0);
                  }
                } else {
                  labels = reportData.categories.take(7).toList();
                  values = List.filled(labels.length, 0.0);
                  for (var series in reportData.series) {
                    for (int i = 0; i < series.data.length && i < values.length; i++) {
                      values[i] += series.data[i].toDouble();
                    }
                  }
                }
                final double maxDataValue = values.reduce((curr, next) => curr > next ? curr : next);
                final double chartMaxValue = maxDataValue <= 0 ? 10.0 : maxDataValue * 1.2;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    const double leftLabelWidth = 35.0;
                    final double availableWidthForBars = constraints.maxWidth - leftLabelWidth;
                    final double slotWidth = availableWidthForBars / values.length;
                    final double barWidth = slotWidth * 0.4;

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 15.0),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                            
                              ...List.generate(4, (index) {
                              
                                double val = chartMaxValue - (index * (chartMaxValue / 3.0));
                                double topPos = (index / 3.0) * maxHeight;
                                bool isLast = index == 3;

                                return Positioned(
                                  top: topPos - 6, 
                                  left: 0,
                                  right: 0,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 30,
                                        child: Text(
                                           
                                          _formatYAxisLabel(val),
                                          textAlign: TextAlign.left,
                                          style: TextStyle(fontSize: 10, color: Color(greyShade600)),
                                        ),
                                      ),
                                      Expanded(
                                        child: isLast
                                            ? const SizedBox.shrink()
                                            : CustomPaint(
                                                size: const Size(double.infinity, 1),
                                                painter: DashedLinePainter(color: Color(greyShade500).withOpacity(0.3)),
                                              ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              Padding(
                                padding: const EdgeInsets.only(left: leftLabelWidth),
                                child: SizedBox(
                                  height: maxHeight,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                                          children: values.map((val) {
                                            double h = (val / chartMaxValue) * maxHeight;
                                            return _buildManualBar(h, barWidth, maxHeight);
                                          }).toList(),
                                        ),
                                      ),

                                    
                                      Positioned.fill(
                                        top: 3,
                                        child: CustomPaint(
                                          painter: TrendLinePainter(
                                            values: values,
                                            maxHeight: maxHeight,
                                            chartMaxValue: chartMaxValue,
                                            barWidth: barWidth,
                                            slotWidth: slotWidth,
                                          ),
                                        ),
                                      ),
                                      
                                      
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          height: 1,
                                          color: Color(greyShade500).withOpacity(0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: leftLabelWidth),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: labels.map((label) {
                              return Container(
                                width: slotWidth,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  label,
                                  style: TextStyle(fontSize: 10, color: Color(greyShade600), fontWeight: FontWeight.w500),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    );
                  },
                );
              }
              return const SizedBox();
            },
          ),
        ],
      ),
    );
  }


  Widget _buildManualBar(double height, double width, double chartMaxHeight) {
    double segmentHeight = chartMaxHeight / 5;

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Color(chartBar1Color),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
      ),
      child: OverflowBox(
        minHeight: chartMaxHeight,
        maxHeight: chartMaxHeight,
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(height: segmentHeight, width: width, color: Color(chartBar5Color).withValues(alpha: 0.3)),
            Container(height: segmentHeight, width: width, color: Color(chartBar2Color).withValues(alpha: 0.4)),
            Container(height: segmentHeight, width: width, color: Color(chartBar3Color).withValues(alpha: 0.5)),
            Container(height: segmentHeight, width: width, color: Color(chartBar4Color).withValues(alpha: 0.6)),
            Container(height: segmentHeight, width: width, color: Color(chartBar5Color).withValues(alpha: 0.7)),
          ],
        ),
      ),
    );
  }

}


class TrendLinePainter extends CustomPainter {
  final List<double> values;
  final double maxHeight;
  final double chartMaxValue;
  final double barWidth;
  final double slotWidth;

  TrendLinePainter({
    required this.values,
    required this.maxHeight,
    required this.chartMaxValue,
    required this.barWidth,
    required this.slotWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final paint = Paint()
      ..color = Color(chartLineColor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..color = Color(chartLineColor)
      ..style = PaintingStyle.fill;

    final shadowPaint = Paint()
      ..color = Color(chartLineColor).withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final path = Path();
    final shadowPath = Path();

    for (int i = 0; i < values.length; i++) {
      double x = (i * slotWidth) + (slotWidth / 2);
      
    
      double y = maxHeight - (values[i] / chartMaxValue * maxHeight);

      if (i == 0) {
        path.moveTo(x, y);
        shadowPath.moveTo(x, y + 2);
      } else {
        double prevX = ((i - 1) * slotWidth) + (slotWidth / 2);
        double prevY = maxHeight - (values[i - 1] / chartMaxValue * maxHeight);

        double controlX1 = prevX + (x - prevX) / 2;
        double controlY1 = prevY;
        double controlX2 = prevX + (x - prevX) / 2;
        double controlY2 = y;

        path.cubicTo(controlX1, controlY1, controlX2, controlY2, x, y);
        shadowPath.cubicTo(
          controlX1, controlY1 + 2, controlX2, controlY2 + 2, x, y + 2,
        );
      }
    }

    final fillPath = Path.from(path);
    if (values.isNotEmpty) {
      double lastX = ((values.length - 1) * slotWidth) + (slotWidth / 2);
      double firstX = (slotWidth / 2);

      fillPath.lineTo(lastX, maxHeight);
      fillPath.lineTo(firstX, maxHeight);
      fillPath.close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(chartLineColor).withOpacity(0.5),
            Color(chartLineColor).withOpacity(0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, maxHeight))
        ..style = PaintingStyle.fill;

      canvas.drawPath(fillPath, fillPaint);
    }

    canvas.drawPath(shadowPath, shadowPaint);
    canvas.drawPath(path, paint);

    for (int i = 0; i < values.length; i++) {
      double x = (i * slotWidth) + (slotWidth / 2);
      double y = maxHeight - (values[i] / chartMaxValue * maxHeight);

      canvas.drawCircle(Offset(x, y), 5, dotPaint);
      canvas.drawCircle(Offset(x, y), 2.5, Paint()..color = Color(whiteColor));
    }
  }

  @override
  bool shouldRepaint(covariant TrendLinePainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.chartMaxValue != chartMaxValue;
  }
}

class DashedLinePainter extends CustomPainter {
  final Color color;
  DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const double dashWidth = 4;
    const double dashSpace = 4;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
























