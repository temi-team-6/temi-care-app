import 'package:flutter/material.dart';

import '../app.dart';
import '../core/care_models.dart';
import '../core/care_repository.dart';
import 'test_calendar.dart';

const _red = Color(0xFF963D26);
const _muted = Color(0xFF637975);

DateTime _day(DateTime value) {
  final d = value.toLocal();
  return DateTime(d.year, d.month, d.day);
}

bool _sameDay(DateTime a, DateTime b) => _day(a) == _day(b);

/// One resident's day: tests, observation notes and non-urgent requests.
class DailyDigest {
  DailyDigest({
    required this.resident,
    required this.sessions,
    required this.requests,
    this.notes,
    this.notesError,
  });
  final Resident resident;
  final List<SessionRecord> sessions;
  final List<CareRequest> requests;
  final List<Observation>? notes;
  final String? notesError;

  int get stopped => sessions.where((s) => isStopped(s)).length;
  bool get quiet =>
      sessions.isEmpty && requests.isEmpty && (notes ?? const []).isEmpty;
}

/// Builds today's digest from dashboard data plus each resident's notes.
/// Urgent requests are left out: they are announced immediately instead.
Future<List<DailyDigest>> loadDailyDigests(
  CareRepository repository,
  DashboardData data, {
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  return Future.wait(
    data.prioritized.map((summary) async {
      final id = summary.resident.id;
      List<Observation>? notes;
      String? notesError;
      try {
        notes = (await repository.observations(
          id,
        )).where((o) => _sameDay(o.createdAt, now)).toList();
      } catch (e) {
        notesError = errorMessage(e);
      }
      return DailyDigest(
        resident: summary.resident,
        sessions: sessionsOn(summary.sessions ?? const [], now),
        requests: data
            .requestsFor(id)
            .where((r) => !r.urgent && _sameDay(r.createdAt, now))
            .toList(),
        notes: notes,
        notesError: notesError,
      );
    }),
  );
}

/// "관찰 일일 요약": everything non-urgent from today, grouped per resident.
/// Pops with a resident id when the caregiver wants to open that person.
class DailySummaryScreen extends StatefulWidget {
  const DailySummaryScreen({
    super.key,
    required this.repository,
    required this.data,
    this.today,
  });
  final CareRepository repository;
  final DashboardData data;
  final DateTime? today;

  @override
  State<DailySummaryScreen> createState() => _DailySummaryScreenState();
}

class _DailySummaryScreenState extends State<DailySummaryScreen> {
  late Future<List<DailyDigest>> digests = loadDailyDigests(
    widget.repository,
    widget.data,
    today: widget.today,
  );

  @override
  Widget build(BuildContext context) {
    final now = widget.today ?? DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 관찰 요약')),
      body: FutureBuilder<List<DailyDigest>>(
        future: digests,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!;
          final active = items.where((d) => !d.quiet).toList();
          final quiet = items.where((d) => d.quiet).toList();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                '${now.month}월 ${now.day}일',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '긴급한 일은 바로 알림으로 받고, 나머지 관찰은 여기에서 하루치를 모아 봅니다.',
                style: TextStyle(color: _muted, height: 1.6, fontSize: 13),
              ),
              const SizedBox(height: 18),
              if (active.isEmpty)
                const Text(
                  '오늘은 아직 새 검사나 관찰 기록이 없습니다.',
                  key: Key('digest-empty'),
                  style: TextStyle(color: _muted),
                ),
              for (final d in active) ...[
                _DigestCard(digest: d),
                const SizedBox(height: 14),
              ],
              if (quiet.isNotEmpty && active.isNotEmpty)
                Text(
                  '오늘 기록 없음: ${quiet.map((d) => '${d.resident.name}님').join(', ')}',
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              const SizedBox(height: 16),
              const Text(
                '이 요약은 기록을 모아 보여 줄 뿐이며 건강 상태를 판단하지 않습니다.',
                style: TextStyle(fontSize: 11, color: _muted, height: 1.6),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DigestCard extends StatelessWidget {
  const _DigestCard({required this.digest});
  final DailyDigest digest;

  Widget _chip(String label, {bool warn = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: warn ? const Color(0xFFF7E3DC) : const Color(0xFFE6F0EF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: warn ? _red : teal,
      ),
    ),
  );

  String _time(DateTime t) => displayTime(t).substring(11);

  @override
  Widget build(BuildContext context) {
    final d = digest;
    final notes = d.notes ?? const <Observation>[];
    return Container(
      key: ValueKey('digest-${d.resident.id}'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${d.resident.name}님',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip('검사 ${d.sessions.length}회'),
              if (d.stopped > 0) _chip('중단 ${d.stopped}회', warn: true),
              _chip('관찰 ${notes.length}건'),
              if (d.requests.isNotEmpty) _chip('확인 대기 ${d.requests.length}건'),
            ],
          ),
          if (d.notesError != null) ...[
            const SizedBox(height: 10),
            Text(
              '관찰 기록을 불러오지 못했습니다. ${d.notesError}',
              style: const TextStyle(color: _red, fontSize: 12),
            ),
          ],
          for (final r in d.requests) ...[
            const SizedBox(height: 10),
            Text(
              '확인 대기 · ${r.text}',
              style: const TextStyle(height: 1.5, fontWeight: FontWeight.w600),
            ),
          ],
          for (final o in notes.take(4)) ...[
            const SizedBox(height: 10),
            Text(
              '${_time(o.createdAt)} · ${o.sourceLabel}',
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
            const SizedBox(height: 2),
            Text(o.text, style: const TextStyle(height: 1.5)),
          ],
          if (notes.length > 4)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '외 ${notes.length - 4}건은 어르신 화면에서 볼 수 있어요.',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: ValueKey('digest-open-${d.resident.id}'),
              onPressed: () => Navigator.of(context).pop(d.resident.id),
              child: const Text('어르신 화면 보기'),
            ),
          ),
        ],
      ),
    );
  }
}
