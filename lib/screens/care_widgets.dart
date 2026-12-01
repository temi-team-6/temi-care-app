import 'package:flutter/material.dart';

import '../app.dart';
import '../core/auth_client.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';
import 'session_detail.dart';
import 'test_calendar.dart';
import 'write_widgets.dart';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = 20});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE1E8E1)),
    ),
    child: child,
  );
}

class CareBadge extends StatelessWidget {
  const CareBadge(this.label, {super.key, this.urgent = false, this.labelKey});
  final String label;
  final bool urgent;
  final Key? labelKey;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: urgent ? const Color(0xFFFFE8DE) : const Color(0xFFE5EEEA),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      key: labelKey,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: urgent ? const Color(0xFF963D26) : teal,
      ),
    ),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(
      children: [
        Icon(icon, color: teal, size: 32),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF637975), height: 1.6),
        ),
      ],
    ),
  );
}

class PersonHeading extends StatelessWidget {
  const PersonHeading(this.resident, {super.key});
  final Resident resident;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 30,
        backgroundColor: const Color(0xFFDCE9E4),
        child: Text(
          resident.name.isEmpty ? '?' : resident.name.characters.first,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: teal,
          ),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${resident.name}님',
              key: ValueKey('person-name-${resident.id}'),
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              resident.birthLabel,
              style: const TextStyle(color: Color(0xFF637975)),
            ),
          ],
        ),
      ),
    ],
  );
}

class CountTile extends StatelessWidget {
  const CountTile({super.key, required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => SurfaceCard(
    padding: 16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF637975), fontSize: 13),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class ResidentTile extends StatelessWidget {
  const ResidentTile({
    super.key,
    required this.summary,
    required this.requests,
    required this.onTap,
    this.selected = false,
  });
  final ResidentSummary summary;
  final List<CareRequest>? requests;
  final VoidCallback onTap;

  /// Shown in the detail pane next to the list (tablet layout).
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final latest = summary.latest;
    final urgent = requests?.any((r) => r.urgent) ?? false;
    final label = requests == null
        ? '요청 정보 미확인'
        : requests!.isEmpty
        ? '확인 요청 없음'
        : urgent
        ? '즉시 확인 요청'
        : '확인 요청 ${requests!.length}건';
    return Material(
      color: selected ? const Color(0xFFEAF4F2) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: selected
            ? const BorderSide(color: teal, width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${summary.resident.name}님',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CareBadge(label, urgent: urgent),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, color: teal, size: 18),
                ],
              ),
              const SizedBox(height: 10),
              if (summary.error != null)
                const Text(
                  '검사 기록 조회 실패',
                  style: TextStyle(color: Color(0xFF963D26)),
                )
              else if (latest == null)
                const Text(
                  '검사 기록 없음',
                  style: TextStyle(color: Color(0xFF637975)),
                )
              else ...[
                Text(
                  '${latest.statusLabel} · ${displayTime(latest.startedAt)}',
                  style: const TextStyle(
                    color: Color(0xFF637975),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '보행 ${latest.speedLabel}${latest.synthetic ? ' · 시연용 가상 기록' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.5,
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

class RequestSection extends StatelessWidget {
  const RequestSection({
    super.key,
    required this.requests,
    required this.repository,
    required this.onChanged,
    this.residentId,
    this.globalOnly = false,
    this.error,
    this.title = '확인할 내용',
  });
  final List<CareRequest>? requests;
  final CareRepository repository;
  final Future<void> Function() onChanged;
  final int? residentId;
  final bool globalOnly;
  final String? error;
  final String title;
  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        if (requests == null)
          Text(
            error ?? '확인 요청 정보를 불러오지 못했습니다.',
            style: const TextStyle(color: Color(0xFF963D26), height: 1.6),
          )
        else if (requests!.isEmpty)
          const Text(
            '현재 대기 중인 확인 요청이 없습니다.',
            style: TextStyle(color: Color(0xFF637975), height: 1.6),
          )
        else
          for (final request in requests!)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CareBadge(request.priorityLabel, urgent: request.urgent),
                  const SizedBox(height: 10),
                  Text(request.text, style: const TextStyle(height: 1.6)),
                  if (request.hasExplanation) ...[
                    const SizedBox(height: 10),
                    RequestExplanation(request),
                  ],
                  const SizedBox(height: 12),
                  RequestAnswerCard(
                    key: ValueKey('request-${request.id}'),
                    request: request,
                    repository: repository,
                    onChanged: onChanged,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    displayTime(request.createdAt),
                    style: const TextStyle(
                      color: Color(0xFF637975),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
        CompletedRequests(
          repository: repository,
          residentId: residentId,
          globalOnly: globalOnly,
          // A new request list (each refresh) reloads an open history.
          revision: requests,
        ),
      ],
    ),
  );
}

class ResidentDetails extends StatefulWidget {
  const ResidentDetails({
    super.key,
    required this.repository,
    required this.summary,
    required this.requests,
    required this.requestsError,
    required this.onRefresh,
  });
  final CareRepository repository;
  final ResidentSummary summary;
  final List<CareRequest>? requests;
  final String? requestsError;
  final Future<void> Function() onRefresh;
  @override
  State<ResidentDetails> createState() => _ResidentDetailsState();
}

class _ResidentDetailsState extends State<ResidentDetails> {
  Resident? profile;
  List<Observation>? notes;
  String? error;
  String? notesError;
  bool loading = true;
  bool notesLoading = false;
  int limit = 5;

  Future<void> _reloadNotes() async {
    if (notesLoading) return;
    setState(() {
      notesLoading = true;
      notesError = null;
    });
    try {
      final latest = await widget.repository.observations(
        widget.summary.resident.id,
      );
      if (mounted) setState(() => notes = latest);
    } catch (e) {
      if (mounted) setState(() => notesError = errorMessage(e));
    } finally {
      if (mounted) setState(() => notesLoading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ResidentDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A dashboard refresh hands over a new summary: reload quietly, keeping
    // the current content on screen until the new data arrives.
    if (!identical(oldWidget.summary, widget.summary)) {
      _load(quiet: profile != null && error == null);
    }
  }

  Future<void> _load({bool quiet = false}) async {
    if (quiet && loading) return;
    setState(() {
      if (!quiet) loading = true;
      error = null;
      notesError = null;
    });
    List<Observation>? nextNotes;
    String? nextNotesError;
    final noteTask = widget.repository
        .observations(widget.summary.resident.id)
        .then<void>(
          (value) {
            nextNotes = value;
          },
          onError: (Object e) {
            nextNotesError = errorMessage(e);
          },
        );
    try {
      final nextProfile = await widget.repository.resident(
        widget.summary.resident.id,
      );
      await noteTask;
      if (mounted) {
        setState(() {
          profile = nextProfile;
          notes = nextNotes;
          notesError = nextNotesError;
        });
      }
    } catch (e) {
      // A failed quiet refresh keeps the details already on screen.
      if (mounted && !quiet) setState(() => error = errorMessage(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _openSession(BuildContext context, SessionRecord session) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionDetailScreen(
          repository: widget.repository,
          residentId: widget.summary.resident.id,
          name: widget.summary.resident.name,
          session: session,
        ),
      ),
    );
  }

  Widget _history() {
    final summary = widget.summary;
    final sessions = summary.sessions;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (summary.error == null && sessions != null) ...[
            WeekStrip(
              name: summary.resident.name,
              sessions: sessions,
              onOpenSession: (s) => _openSession(context, s),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1),
            ),
          ],
          const Text(
            '최근 검사 기록',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (summary.error != null) ...[
            Text(
              summary.error!,
              style: const TextStyle(color: Color(0xFF963D26), height: 1.6),
            ),
            TextButton(
              onPressed: widget.onRefresh,
              child: const Text('기록 다시 불러오기'),
            ),
          ] else if (sessions == null || sessions.isEmpty)
            const Text(
              '아직 검사 기록이 없습니다.',
              style: TextStyle(color: Color(0xFF637975)),
            )
          else ...[
            Text(
              '전체 ${sessions.length}회 · 최근 순',
              style: const TextStyle(color: Color(0xFF637975), fontSize: 12),
            ),
            for (final session in sessions.take(limit)) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1),
              ),
              InkWell(
                key: ValueKey('session-${session.id}'),
                onTap: () => _openSession(context, session),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        displayTime(session.startedAt),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Text(
                      '자세히',
                      style: TextStyle(color: teal, fontSize: 12),
                    ),
                    const Icon(Icons.chevron_right, color: teal, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  CareBadge(session.statusLabel),
                  if (session.synthetic) const CareBadge('시연용 가상 기록'),
                ],
              ),
              const SizedBox(height: 12),
              Text('보행 속도  ${session.speedLabel}'),
              const SizedBox(height: 8),
              Text(
                '말하며 걷기 비용 · 동물 이름 ${_percent(session.animalsCost)} / 거꾸로 세기 ${_percent(session.countdownCost)}',
                style: const TextStyle(
                  color: Color(0xFF637975),
                  fontSize: 12,
                  height: 1.7,
                ),
              ),
              if (session.invalidTrials > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '무효 측정 ${session.invalidTrials}회',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF637975),
                    ),
                  ),
                ),
            ],
            if (sessions.length > limit)
              TextButton(
                onPressed: () => setState(() => limit += 5),
                child: const Text('기록 더 보기'),
              ),
            const SizedBox(height: 16),
            const Text(
              '말하며 걷기 비용은 단순 보행과 동시에 과제를 수행한 보행의 차이를 나타냅니다. 이 기록만으로 건강 상태를 판단하지 않습니다.',
              style: TextStyle(
                fontSize: 11,
                height: 1.6,
                color: Color(0xFF637975),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _percent(double? value) =>
      value == null ? '측정값 없음' : '${value.toStringAsFixed(1)}%';

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return Column(
        children: [
          ErrorNotice(error!),
          TextButton(onPressed: _load, child: const Text('상세 정보 다시 불러오기')),
        ],
      );
    }
    final latest = widget.summary.latest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ink,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '최근 검사 요약',
                style: TextStyle(color: Color(0xFFC7D9D5), fontSize: 13),
              ),
              const SizedBox(height: 16),
              Text(
                widget.summary.error != null
                    ? '기록 조회 실패'
                    : latest == null
                    ? '아직 검사 기록이 없어요'
                    : latest.statusLabel,
                style: const TextStyle(
                  fontSize: 24,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (latest != null) ...[
                Text(
                  displayTime(latest.startedAt),
                  style: const TextStyle(color: Color(0xFFC7D9D5)),
                ),
                const SizedBox(height: 18),
                Text(
                  '보행 속도  ${latest.speedLabel}',
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                ),
                if (latest.synthetic)
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text(
                      '시연용 가상 기록',
                      style: TextStyle(color: Color(0xFFC7D9D5), fontSize: 12),
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        RequestSection(
          requests: widget.requests,
          error: widget.requestsError,
          repository: widget.repository,
          residentId: widget.summary.resident.id,
          onChanged: widget.onRefresh,
        ),
        const SizedBox(height: 20),
        if (widget.repository.auth.user?.role == UserRole.staff) ...[
          SurfaceCard(
            child: NoteComposer(
              key: ValueKey('note-composer-${widget.summary.resident.id}'),
              repository: widget.repository,
              resident: profile!,
              onSaved: _reloadNotes,
              onCheck: _reloadNotes,
            ),
          ),
          const SizedBox(height: 20),
        ],
        _history(),
        const SizedBox(height: 20),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '관찰 기록',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              if (notesLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: LinearProgressIndicator(),
                ),
              if (notesError != null) ...[
                Text(
                  notesError!,
                  style: const TextStyle(color: Color(0xFF963D26), height: 1.6),
                ),
                TextButton(
                  onPressed: notesLoading ? null : _reloadNotes,
                  child: const Text('관찰 기록 다시 불러오기'),
                ),
              ] else if (notes == null || notes!.isEmpty)
                const Text(
                  '아직 등록된 관찰 기록이 없습니다.',
                  style: TextStyle(color: Color(0xFF637975)),
                )
              else
                for (final note in notes!.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(note.text, style: const TextStyle(height: 1.6)),
                        const SizedBox(height: 7),
                        Text(
                          '${note.sourceLabel} · ${displayTime(note.createdAt)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF637975),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '${profile!.name}님 · ${profile!.birthLabel}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF637975)),
        ),
      ],
    );
  }
}


/// Shows why the agent is asking. The server writes a rule-based draft and
/// Claude may polish it; the app cannot tell which, so the label is neutral.
class RequestExplanation extends StatelessWidget {
  const RequestExplanation(this.request, {super.key});
  final CareRequest request;
  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('request-explanation-${request.id}'),
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF5F4),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFD3E4E1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.auto_awesome, size: 16, color: teal),
            SizedBox(width: 6),
            Text(
              '왜 이 질문을 드리나요?',
              style: TextStyle(fontWeight: FontWeight.w700, color: teal),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(request.explanation!.trim(), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 8),
        const Text(
          '검사 기록을 바탕으로 만든 설명이며, 진단이 아닙니다.',
          style: TextStyle(fontSize: 11, color: Color(0xFF637975)),
        ),
      ],
    ),
  );
}
