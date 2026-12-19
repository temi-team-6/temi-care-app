import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import '../core/auth_controller.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';
import '../core/dashboard_controller.dart';
import '../core/live_updates.dart';
import 'care_widgets.dart';
import 'write_widgets.dart';
import 'resident_registration.dart';
import 'weekly_report_screen.dart';
import 'chat_screen.dart';
import 'daily_summary.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.auth,
    this.enableLiveUpdates = false,
    this.liveConnector,
  });
  final AuthController auth;
  final bool enableLiveUpdates;
  final Future<LiveSocket> Function()? liveConnector;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final DashboardController dashboard;
  LiveUpdates? live;
  String query = '';
  bool onlyRequests = false;
  int? staffSelectedId;
  bool addingResident = false;
  int? reportResidentId;
  int? chatResidentId;
  bool get _allowLiveRefresh =>
      !widget.auth.saving &&
      !widget.auth.hasPendingInput &&
      !addingResident &&
      chatResidentId == null &&
      widget.auth.user != null;
  Future<void> _refresh() async {
    if (!widget.auth.saving) await dashboard.load();
  }

  @override
  void initState() {
    super.initState();
    dashboard = DashboardController(CareRepository(widget.auth))
      ..addListener(_announceArrivals);
    unawaited(dashboard.load());
    if (widget.enableLiveUpdates) {
      WidgetsBinding.instance.addObserver(this);
      live = LiveUpdates(
        connect: widget.liveConnector ?? widget.auth.openLive,
        refresh: () async {
          await dashboard.load(canApply: () => _allowLiveRefresh);
          // An editor may have opened while REST was still in flight.
          if (!_allowLiveRefresh) live?.invalidate();
        },
        canRefresh: () => !dashboard.loading && _allowLiveRefresh,
      )..addListener(_liveChanged);
      if (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        live!.start();
      }
    }
  }

  /// Proactive alert: when the agent creates a new request while the app is
  /// open, show a banner instead of silently refreshing the list.
  void _announceArrivals() {
    if (!mounted) return;
    if (dashboard.arrivals.isEmpty) {
      _announceFinished();
      return;
    }
    // A new request outranks a "test finished" notice from the same refresh.
    dashboard.takeFinished();
    dashboard.takeStarted();
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final items = dashboard.takeArrivals();
    final first = items.first;
    final urgent = first.urgent;
    final guardian = widget.auth.user?.role == UserRole.guardian;
    final noun = guardian ? '질문' : '확인 요청';
    final message = urgent
        ? '즉시 확인이 필요한 요청이 도착했어요'
        : items.length == 1
        ? '새 $noun이 도착했어요'
        : '새 $noun ${items.length}건이 도착했어요';
    final residentId = first.residentId;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('arrival-banner'),
          behavior: SnackBarBehavior.floating,
          // A banner with an action would otherwise stay until tapped.
          persist: false,
          backgroundColor: urgent ? const Color(0xFF963D26) : teal,
          duration: Duration(seconds: urgent ? 10 : 5),
          content: Row(
            children: [
              Icon(
                urgent ? Icons.priority_high : Icons.notifications_active,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          action: residentId == null
              ? null
              : SnackBarAction(
                  key: const Key('arrival-open'),
                  label: '보기',
                  textColor: Colors.white,
                  onPressed: () {
                    if (!mounted) return;
                    setState(() {
                      reportResidentId = null;
                      chatResidentId = null;
                      if (guardian) {
                        dashboard.select(residentId);
                      } else {
                        staffSelectedId = residentId;
                      }
                    });
                  },
                ),
        ),
      );
  }

  /// "검사 끝남" notice: a walking test ended while the app was open.
  void _announceFinished() {
    if (dashboard.finished.isEmpty) {
      _announceStarted();
      return;
    }
    dashboard.takeStarted(); // The result says more than "it began".
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final first = dashboard.takeFinished().first;
    final name = first.resident.name;
    final message = first.aborted
        ? '$name님 걷기 검사가 중단됐어요'
        : first.session.speed == null
        ? '$name님 오늘 검사가 끝났어요'
        : '$name님 오늘 검사가 끝났어요 · ${first.session.speedLabel}';
    final residentId = first.resident.id;
    final guardian = widget.auth.user?.role == UserRole.guardian;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('finished-banner'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          backgroundColor: first.aborted ? const Color(0xFF6B5B3E) : teal,
          duration: const Duration(seconds: 5),
          content: Row(
            children: [
              Icon(
                first.aborted ? Icons.pause_circle_outline : Icons.check_circle,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          action: SnackBarAction(
            key: const Key('finished-open'),
            label: '보기',
            textColor: Colors.white,
            onPressed: () {
              if (!mounted) return;
              setState(() {
                reportResidentId = null;
                chatResidentId = null;
                if (guardian) {
                  dashboard.select(residentId);
                } else {
                  staffSelectedId = residentId;
                }
              });
            },
          ),
        ),
      );
  }

  /// "검사 시작" notice for staff: short, no sound, no colour alarm.
  /// Guardians only hear about results, so they never see this.
  void _announceStarted() {
    if (dashboard.started.isEmpty) return;
    final first = dashboard.takeStarted().first;
    if (widget.auth.user?.role == UserRole.guardian) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final residentId = first.resident.id;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('started-banner'),
          behavior: SnackBarBehavior.floating,
          persist: false,
          backgroundColor: const Color(0xFF3F5257),
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.directions_walk, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text('${first.resident.name}님이 검사를 시작했어요')),
            ],
          ),
          action: SnackBarAction(
            key: const Key('started-open'),
            label: '보기',
            textColor: Colors.white,
            onPressed: () {
              if (!mounted) return;
              setState(() {
                reportResidentId = null;
                chatResidentId = null;
                staffSelectedId = residentId;
              });
            },
          ),
        ),
      );
  }

  void _liveChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      live?.start();
    } else {
      live?.pause();
    }
    _liveChanged();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  /// Banners live in the app-wide messenger, so they would survive a logout
  /// and appear over the next account's screens. Clear them with the home.
  ScaffoldMessengerState? _messenger;

  @override
  void dispose() {
    _messenger?.clearSnackBars();
    WidgetsBinding.instance.removeObserver(this);
    live?.removeListener(_liveChanged);
    live?.dispose();
    dashboard.removeListener(_announceArrivals);
    dashboard.dispose();
    super.dispose();
  }

  Widget _person(ResidentSummary summary, DashboardData data) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PersonHeading(summary.resident),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            key: const Key('open-weekly-report'),
            onPressed: widget.auth.saving
                ? null
                : () => setState(() => reportResidentId = summary.resident.id),
            icon: const Icon(Icons.bar_chart),
            label: const Text('주간 리포트'),
          ),
          if (widget.auth.user?.role == UserRole.guardian)
            OutlinedButton.icon(
              key: const Key('open-chat'),
              onPressed: widget.auth.saving
                  ? null
                  : () => setState(() => chatResidentId = summary.resident.id),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('질문 챗봇'),
            ),
        ],
      ),
      const SizedBox(height: 22),
      ResidentDetails(
        // Keyed by person only: an automatic refresh updates the details in
        // place instead of rebuilding them, so the scroll position is kept.
        key: ValueKey('${summary.resident.id}'),
        repository: dashboard.repository,
        summary: summary,
        requests: data.requests == null
            ? null
            : data.requestsFor(summary.resident.id),
        requestsError: data.requestsError,
        onRefresh: _refresh,
      ),
    ],
  );

  Widget _guardian(DashboardData data) {
    if (data.residents.isEmpty) {
      return const EmptyPanel(
        icon: Icons.person_outline,
        title: '연결된 어르신이 없습니다',
        message: '담당자에게 계정의 어르신 연결을 확인해 주세요.',
      );
    }
    final selected = data.residents.firstWhere(
      (r) => r.resident.id == dashboard.selectedId,
      orElse: () => data.residents.first,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '소중한 분의 일상, 함께 살펴요.',
          style: TextStyle(color: Color(0xFF637975), height: 1.6),
        ),
        const SizedBox(height: 22),
        if (data.residents.length > 1) ...[
          DropdownButtonFormField<int>(
            key: ValueKey('resident-picker-${selected.resident.id}'),
            initialValue: selected.resident.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: '어르신 선택'),
            items: data.residents
                .map(
                  (s) => DropdownMenuItem(
                    value: s.resident.id,
                    child: Text('${s.resident.name}님'),
                  ),
                )
                .toList(),
            onChanged: widget.auth.saving
                ? null
                : (id) {
                    if (id != null) dashboard.select(id);
                  },
          ),
          const SizedBox(height: 24),
        ],
        if ((data.requests ?? []).any((r) => r.residentId == null)) ...[
          RequestSection(
            requests: data.requests!
                .where((r) => r.residentId == null)
                .toList(),
            title: '공통 확인 요청',
            repository: dashboard.repository,
            onChanged: _refresh,
            globalOnly: true,
          ),
          const SizedBox(height: 20),
        ],
        _person(selected, data),
      ],
    );
  }

  /// Tablet (two panes): the person beside the list. Until one is tapped,
  /// the first by priority is shown so the right pane is never empty.
  int? _shownStaffId(DashboardData data) =>
      data.residents.any((s) => s.resident.id == staffSelectedId)
      ? staffSelectedId
      : data.prioritized.firstOrNull?.resident.id;

  Widget _staffPane(DashboardData data) {
    final id = _shownStaffId(data);
    final shown = data.residents.where((s) => s.resident.id == id).firstOrNull;
    if (shown == null) {
      return const EmptyPanel(
        icon: Icons.people_outline,
        title: '담당 어르신이 없습니다',
        message: '담당자에게 계정 연결을 확인해 주세요.',
      );
    }
    return _person(shown, data);
  }

  Widget _staff(DashboardData data, {bool wide = false}) {
    final selected = data.residents
        .where((s) => s.resident.id == staffSelectedId)
        .firstOrNull;
    if (selected != null && !wide) return _person(selected, data);
    final shownId = wide ? _shownStaffId(data) : null;
    final visible = data.prioritized
        .where(
          (s) =>
              s.resident.name.toLowerCase().contains(
                query.trim().toLowerCase(),
              ) &&
              (!onlyRequests ||
                  data.requests == null ||
                  data.requestsFor(s.resident.id).isNotEmpty),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${widget.auth.user!.name}님의 담당 현황',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: CountTile(
                label: '담당 어르신',
                value: '${data.residents.length}명',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CountTile(
                label: '대기 요청',
                value: data.requests == null
                    ? '미확인'
                    : '${data.requests!.length}건',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (data.requestsError != null) ...[
          ErrorNotice('확인 요청 정보를 불러오지 못했습니다. ${data.requestsError}'),
          const SizedBox(height: 16),
        ],
        if ((data.requests ?? []).any((r) => r.residentId == null)) ...[
          RequestSection(
            requests: data.requests!
                .where((r) => r.residentId == null)
                .toList(),
            title: '공통 확인 요청',
            repository: dashboard.repository,
            onChanged: _refresh,
            globalOnly: true,
          ),
          const SizedBox(height: 20),
        ],
        TextField(
          key: const Key('resident-search'),
          onChanged: (value) => setState(() => query = value),
          decoration: const InputDecoration(
            hintText: '어르신 이름으로 검색',
            prefixIcon: Icon(Icons.search),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          children: [
            ChoiceChip(
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: const Text('전체'),
              selected: !onlyRequests || data.requests == null,
              onSelected: (_) => setState(() => onlyRequests = false),
            ),
            ChoiceChip(
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              key: const Key('requests-filter'),
              label: const Text('확인 요청 있는 분'),
              selected: onlyRequests && data.requests != null,
              onSelected: data.requests == null
                  ? null
                  : (_) => setState(() => onlyRequests = true),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                '담당 어르신',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              key: const Key('add-resident'),
              onPressed: widget.auth.saving
                  ? null
                  : () => setState(() => addingResident = true),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('어르신 추가'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          '요청의 우선순위 순으로 표시합니다.',
          style: TextStyle(color: Color(0xFF637975), fontSize: 12),
        ),
        const SizedBox(height: 14),
        if (visible.isEmpty)
          EmptyPanel(
            icon: Icons.people_outline,
            title: data.residents.isEmpty ? '담당 어르신이 없습니다' : '조건에 맞는 어르신이 없습니다',
            message: data.residents.isEmpty
                ? '담당자에게 계정 연결을 확인해 주세요.'
                : '검색어나 필터를 바꿔 다시 확인해 주세요.',
          ),
        for (final summary in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ResidentTile(
              key: ValueKey('resident-${summary.resident.id}'),
              summary: summary,
              selected: summary.resident.id == shownId,
              requests: data.requests == null
                  ? null
                  : data.requestsFor(summary.resident.id),
              onTap: () {
                FocusScope.of(context).unfocus();
                setState(() => staffSelectedId = summary.resident.id);
              },
            ),
          ),
        const SizedBox(height: 4),
        SurfaceCard(
          padding: 0,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
            key: const Key('daily-summary-card'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            leading: const Icon(Icons.summarize_outlined, color: teal),
            title: const Text(
              '오늘의 관찰 요약',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text('긴급하지 않은 기록을 하루치로 모아 봅니다'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openDailySummary(data),
          ),
          ),
        ),
      ],
    );
  }

  Future<void> _openDailySummary(DashboardData data) async {
    FocusScope.of(context).unfocus();
    final residentId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => DailySummaryScreen(
          repository: dashboard.repository,
          data: data,
        ),
      ),
    );
    if (!mounted || residentId == null) return;
    setState(() => staffSelectedId = residentId);
  }

  /// Loading bar and errors shown above the content.
  List<Widget> _notices(DashboardData? data, {required bool registering}) => [
    if (!registering && dashboard.loading) ...[
      const LinearProgressIndicator(),
      const SizedBox(height: 18),
      if (data == null) const Text('어르신 정보를 불러오고 있습니다.'),
    ],
    if (widget.auth.error != null) ...[
      ErrorNotice(widget.auth.error!),
      const SizedBox(height: 16),
    ],
    if (!registering && dashboard.error != null) ...[
      ErrorNotice(
        data == null
            ? dashboard.error!
            : '새로고침하지 못해 이전 정보를 표시합니다. ${dashboard.error}',
      ),
      TextButton(
        onPressed: widget.auth.saving ? null : _refresh,
        child: const Text('다시 불러오기'),
      ),
      const SizedBox(height: 16),
    ],
  ];

  /// Handled-request history and when the data was last loaded.
  List<Widget> _footer(DashboardData data, {required bool withHistory}) => [
    if (withHistory)
      CompletedRequests(
        repository: dashboard.repository,
        title: '전체 처리 기록 보기',
        revision: data.loadedAt,
      ),
    const SizedBox(height: 22),
    Text(
      '마지막 조회 ${displayTime(data.loadedAt)}',
      style: const TextStyle(fontSize: 11, color: Color(0xFF637975)),
    ),
    if (live != null) ...[
      const SizedBox(height: 8),
      Text(
        widget.auth.hasPendingInput && live!.pending
            ? '작성 중인 내용을 유지하고 있습니다. 작성을 마치면 자동 갱신합니다.'
            : live!.online
            ? '요청 실시간 수신 · 기록은 30초마다 갱신'
            : '실시간 연결 재시도 중 · 기록은 30초마다 확인',
        style: const TextStyle(fontSize: 11, color: Color(0xFF637975)),
      ),
    ],
  ];

  /// Tablet landscape for staff: the resident list stays on the left and the
  /// chosen person (or the weekly report / registration) fills the right.
  Widget _twoPanes({
    required DashboardData data,
    required AppUser user,
    required bool registering,
    required bool subview,
    required ResidentSummary? viewed,
    required VoidCallback back,
  }) {
    Widget right;
    if (registering) {
      right = ResidentRegistration(staffName: user.name);
    } else if (subview && viewed == null) {
      right = const Text('어르신 정보를 확인할 수 없습니다. 목록으로 돌아가 주세요.');
    } else if (reportResidentId != null) {
      right = WeeklyReportScreen(
        key: ValueKey('report-$reportResidentId'),
        summary: viewed!,
        onRefresh: _refresh,
      );
    } else if (chatResidentId != null) {
      right = ChatScreen(
        key: ValueKey('chat-$chatResidentId'),
        resident: viewed!.resident,
        repository: dashboard.repository,
        onRecords: () {
          back();
          unawaited(_refresh());
        },
      );
    } else {
      right = _staffPane(data);
    }
    return Row(
      key: const Key('two-panes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 420,
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              key: const Key('home-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 24),
              children: [
                CareBadge(
                  '${user.roleLabel} 홈',
                  labelKey: const Key('role-home'),
                ),
                const SizedBox(height: 16),
                ..._notices(data, registering: registering),
                _staff(data, wide: true),
                const SizedBox(height: 16),
                ..._footer(data, withHistory: true),
              ],
            ),
          ),
        ),
        const VerticalDivider(width: 1, color: Color(0xFFE1E8E1)),
        Expanded(
          child: ListView(
            key: const Key('detail-pane'),
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: right,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.user;
    if (user == null) return const SizedBox.shrink();
    final guardian = user.role == UserRole.guardian;
    return AnimatedBuilder(
      animation: dashboard,
      builder: (context, _) {
        final data = dashboard.data;
        // Tablet landscape: staff see the list and the chosen person side by
        // side. Phones and portrait tablets keep the one-column layout.
        final wide = !guardian && MediaQuery.sizeOf(context).width >= 900;
        final inDetail =
            !wide &&
            !guardian &&
            data != null &&
            data.residents.any((s) => s.resident.id == staffSelectedId);
        final registering = !guardian && addingResident;
        final subview = reportResidentId != null || chatResidentId != null;
        final hasBack = inDetail || registering || subview;
        final viewed = data?.residents
            .where((s) => s.resident.id == (reportResidentId ?? chatResidentId))
            .firstOrNull;
        void back() => setState(() {
          if (subview) {
            reportResidentId = null;
            chatResidentId = null;
          } else if (registering) {
            addingResident = false;
          } else {
            staffSelectedId = null;
          }
        });
        return PopScope(
          canPop: !hasBack && !widget.auth.saving,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && hasBack && !widget.auth.saving) {
              back();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: canvas,
              leading: hasBack
                  ? IconButton(
                      key: const Key('back-to-list'),
                      tooltip: subview ? '어르신 상세로' : '전체 목록으로',
                      onPressed: widget.auth.saving ? null : back,
                      icon: const Icon(Icons.arrow_back),
                    )
                  : null,
              title: const Text(
                'temi care',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
              actions: [
                if (!guardian && dashboard.data != null)
                  IconButton(
                    key: const Key('daily-summary'),
                    tooltip: '오늘의 관찰 요약',
                    onPressed: () => _openDailySummary(dashboard.data!),
                    icon: const Icon(Icons.summarize_outlined),
                  ),
                IconButton(
                  key: const Key('refresh'),
                  tooltip: '새로고침',
                  onPressed:
                      dashboard.loading || widget.auth.saving || registering
                      ? null
                      : _refresh,
                  icon: const Icon(Icons.refresh),
                ),
                TextButton(
                  key: const Key('logout'),
                  onPressed: widget.auth.busy || widget.auth.saving
                      ? null
                      : widget.auth.logout,
                  child: const Text('로그아웃'),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: SafeArea(
              child: wide && data != null
                  ? _twoPanes(
                      data: data,
                      user: user,
                      registering: registering,
                      subview: subview,
                      viewed: viewed,
                      back: back,
                    )
                  : RefreshIndicator(
                onRefresh: registering ? () async {} : _refresh,
                child: ListView(
                  key: const Key('home-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(guardian ? 24 : 16),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: guardian ? 10 : 2),
                            CareBadge(
                              '${user.roleLabel} 홈',
                              labelKey: const Key('role-home'),
                            ),
                            const SizedBox(height: 16),
                            if (guardian && !inDetail) ...[
                              Text(
                                '${user.name}님, 반갑습니다.',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  height: 1.4,
                                  letterSpacing: -.8,
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (registering)
                              ResidentRegistration(staffName: user.name),
                            ..._notices(data, registering: registering),
                            if (!registering && data != null) ...[
                              if (subview && viewed == null)
                                const Text('어르신 정보를 확인할 수 없습니다. 목록으로 돌아가 주세요.')
                              else if (reportResidentId != null)
                                WeeklyReportScreen(
                                  key: ValueKey('report-$reportResidentId'),
                                  summary: viewed!,
                                  onRefresh: _refresh,
                                )
                              else if (chatResidentId != null)
                                ChatScreen(
                                  key: ValueKey('chat-$chatResidentId'),
                                  resident: viewed!.resident,
                                  repository: dashboard.repository,
                                  onRecords: () {
                                    back();
                                    unawaited(_refresh());
                                  },
                                )
                              else
                                guardian ? _guardian(data) : _staff(data),
                              const SizedBox(height: 16),
                              ..._footer(data, withHistory: !subview),
                            ],
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
