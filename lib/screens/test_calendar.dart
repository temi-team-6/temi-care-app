import 'package:flutter/material.dart';

import '../app.dart';
import '../core/care_models.dart';

/// How a day's walking tests went, from that day's session records.
enum DayResult { done, stopped, running, none }

const _green = Color(0xFF2F8A5B);
const _red = Color(0xFF963D26);
const _muted = Color(0xFF637975);
const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

DateTime _dateOnly(DateTime value) {
  final d = value.toLocal();
  return DateTime(d.year, d.month, d.day);
}

List<SessionRecord> sessionsOn(List<SessionRecord> sessions, DateTime day) {
  final target = _dateOnly(day);
  return sessions.where((s) => _dateOnly(s.startedAt) == target).toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
}

/// A test that did not finish: aborted, or still "active" after its day
/// has passed (the session was never closed).
bool isStopped(SessionRecord s, {DateTime? now}) {
  if (s.status == 'aborted') return true;
  if (s.status != 'active') return false;
  return _dateOnly(s.startedAt).isBefore(_dateOnly(now ?? DateTime.now()));
}

/// Red if any test that day stopped (problems surface first), green if
/// every test finished, an outline while today's test is still running.
DayResult dayResult(
  List<SessionRecord> sessions,
  DateTime day, {
  DateTime? now,
}) {
  final items = sessionsOn(sessions, day);
  if (items.isEmpty) return DayResult.none;
  if (items.any((s) => isStopped(s, now: now))) return DayResult.stopped;
  if (items.any((s) => s.status == 'active')) return DayResult.running;
  return DayResult.done;
}

/// Day list order: stopped tests first, then by time.
List<SessionRecord> problemsFirst(List<SessionRecord> items, {DateTime? now}) =>
    items.toList()..sort((a, b) {
      final p =
          (isStopped(b, now: now) ? 1 : 0) - (isStopped(a, now: now) ? 1 : 0);
      return p != 0 ? p : a.startedAt.compareTo(b.startedAt);
    });

Color? _fill(DayResult r) => switch (r) {
  DayResult.done => _green,
  DayResult.stopped => _red,
  _ => null,
};

/// Monday of the week containing [day].
DateTime weekStart(DateTime day) {
  final d = _dateOnly(day);
  return d.subtract(Duration(days: d.weekday - 1));
}

class _DayDot extends StatelessWidget {
  const _DayDot({super.key, required this.day, required this.result, this.size = 36});
  final DateTime day;
  final DayResult result;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fill = _fill(result);
    final today = _dateOnly(DateTime.now()) == day;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill ?? const Color(0xFFF0F3F2),
        border: Border.all(
          color: result == DayResult.running
              ? teal
              : today
              ? ink
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: Text(
        '${day.day}',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: fill == null ? ink : Colors.white,
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();
  Widget _item(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 11, color: _muted)),
    ],
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      _item(_green, '모두 완료'),
      _item(_red, '중단 있음'),
      _item(const Color(0xFFD5DDDB), '검사 없음'),
    ],
  );
}

/// This week (Mon–Sun) as seven colored days. Tapping opens the month view.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.name,
    required this.sessions,
    this.today,
    this.onOpenSession,
  });
  final String name;
  final List<SessionRecord> sessions;
  final DateTime? today;

  /// Opens one test's details from the month calendar's day list.
  final void Function(SessionRecord)? onOpenSession;

  @override
  Widget build(BuildContext context) {
    final now = _dateOnly(today ?? DateTime.now());
    final start = weekStart(now);
    final days = [for (var i = 0; i < 7; i++) start.add(Duration(days: i))];
    final doneCount = days
        .where(
          (d) =>
              !d.isAfter(now) &&
              dayResult(sessions, d, now: now) == DayResult.done,
        )
        .length;
    final pastDays = days.where((d) => !d.isAfter(now)).length;
    return InkWell(
      key: const Key('week-strip'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MonthCalendarScreen(
            name: name,
            sessions: sessions,
            today: now,
            onOpenSession: onOpenSession,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(
                  child: Text(
                    '이번 주 검사',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                Text('한 달 보기', style: TextStyle(fontSize: 12, color: teal)),
                Icon(Icons.chevron_right, size: 18, color: teal),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$pastDays일 중 $doneCount일 모두 완료',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(
                    children: [
                      Text(
                        _weekdays[i],
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                      const SizedBox(height: 6),
                      days[i].isAfter(now)
                          ? SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: Text(
                                  '${days[i].day}',
                                  style: const TextStyle(color: Color(0xFFB5C2BF)),
                                ),
                              ),
                            )
                          : _DayDot(
                              key: ValueKey('week-day-${days[i].day}'),
                              day: days[i],
                              result: dayResult(sessions, days[i], now: now),
                              size: 34,
                            ),
                    ],
                  ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const _Legend(),
          ],
        ),
      ),
    );
  }
}

/// One month of colored days; tapping a day lists that day's tests.
class MonthCalendarScreen extends StatefulWidget {
  const MonthCalendarScreen({
    super.key,
    required this.name,
    required this.sessions,
    required this.today,
    this.onOpenSession,
  });
  final String name;
  final List<SessionRecord> sessions;
  final DateTime today;
  final void Function(SessionRecord)? onOpenSession;

  @override
  State<MonthCalendarScreen> createState() => _MonthCalendarScreenState();
}

class _MonthCalendarScreenState extends State<MonthCalendarScreen> {
  late DateTime month = DateTime(widget.today.year, widget.today.month);
  late DateTime selected = widget.today;

  void _shift(int delta) => setState(() {
    month = DateTime(month.year, month.month + delta);
  });

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = lead + daysInMonth;
    final rows = (cells / 7).ceil();
    final monthDays = [
      for (var d = 1; d <= daysInMonth; d++) DateTime(month.year, month.month, d),
    ];
    final done = monthDays
        .where((d) => _result(d) == DayResult.done)
        .length;
    final stopped = monthDays
        .where((d) => _result(d) == DayResult.stopped)
        .length;
    final picked = problemsFirst(
      sessionsOn(widget.sessions, selected),
      now: widget.today,
    );
    final canGoNext = DateTime(month.year, month.month + 1)
        .isBefore(DateTime(widget.today.year, widget.today.month + 1));

    return Scaffold(
      appBar: AppBar(title: Text('${widget.name}님 검사 달력')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('month-prev'),
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${month.year}년 ${month.month}월',
                  key: const Key('month-title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                key: const Key('month-next'),
                onPressed: canGoNext ? () => _shift(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Text(
            '모두 완료 $done일 · 중단 있음 $stopped일',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final w in _weekdays)
                Expanded(
                  child: Text(
                    w,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(child: _cell(r * 7 + c - lead + 1, daysInMonth)),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const _Legend(),
          const Divider(height: 32),
          Text(
            '${selected.month}월 ${selected.day}일 검사',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (picked.isEmpty)
            const Text('이 날은 검사 기록이 없습니다.', style: TextStyle(color: _muted))
          else
            for (final s in picked)
              ListTile(
                key: ValueKey('month-session-${s.id}'),
                contentPadding: EdgeInsets.zero,
                onTap: widget.onOpenSession == null
                    ? null
                    : () => widget.onOpenSession!(s),
                trailing: widget.onOpenSession == null
                    ? null
                    : const Icon(Icons.chevron_right),
                leading: Icon(
                  isStopped(s, now: widget.today)
                      ? Icons.pause_circle
                      : s.status == 'completed'
                      ? Icons.check_circle
                      : Icons.timelapse,
                  color: isStopped(s, now: widget.today)
                      ? _red
                      : s.status == 'completed'
                      ? _green
                      : teal,
                ),
                title: Text(
                  '${displayTime(s.startedAt).substring(11)} · '
                  '${s.status == 'active' && isStopped(s, now: widget.today) ? '검사 끝나지 않음' : s.statusLabel}',
                ),
                subtitle: Text(
                  '보행 ${s.speedLabel}${s.synthetic ? ' · 시연용 가상 기록' : ''}',
                ),
              ),
          const SizedBox(height: 12),
          const Text(
            '색은 그날 검사를 마쳤는지만 나타냅니다. 건강 상태를 판단하지 않습니다.',
            style: TextStyle(fontSize: 11, color: _muted, height: 1.6),
          ),
        ],
      ),
    );
  }

  DayResult _result(DateTime d) =>
      dayResult(widget.sessions, d, now: widget.today);

  Widget _cell(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 40);
    final date = DateTime(month.year, month.month, day);
    final future = date.isAfter(widget.today);
    final isSelected = date == selected;
    return GestureDetector(
      key: ValueKey('month-day-$day'),
      onTap: future ? null : () => setState(() => selected = date),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: isSelected
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: teal, width: 1.5),
              )
            : null,
        child: future
            ? Text('$day', style: const TextStyle(color: Color(0xFFB5C2BF)))
            : _DayDot(
                day: date,
                result: _result(date),
                size: 32,
              ),
      ),
    );
  }
}
