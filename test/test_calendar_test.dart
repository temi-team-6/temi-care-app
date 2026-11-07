import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/core/care_models.dart';
import 'package:temi_care/screens/test_calendar.dart';

SessionRecord session(int id, DateTime at, String status) => SessionRecord(
  id: id,
  startedAt: at,
  status: status,
  synthetic: true,
  speed: 1.15,
  animalsCost: null,
  countdownCost: null,
  invalidTrials: 0,
);

void main() {
  // Saturday 2026-11-07; the week starts Monday 2026-11-02.
  final today = DateTime(2026, 11, 7);
  final sessions = [
    session(1, DateTime(2026, 11, 2, 10), 'completed'),
    session(2, DateTime(2026, 11, 3, 10), 'aborted'),
    session(3, DateTime(2026, 11, 5, 9), 'aborted'),
    session(4, DateTime(2026, 11, 5, 11), 'completed'),
    session(5, DateTime(2026, 10, 20, 10), 'completed'),
  ];

  test('a day is green if any test finished, red if only stopped', () {
    expect(dayResult(sessions, DateTime(2026, 11, 2)), DayResult.done);
    expect(dayResult(sessions, DateTime(2026, 11, 3)), DayResult.stopped);
    expect(dayResult(sessions, DateTime(2026, 11, 5)), DayResult.done);
    expect(dayResult(sessions, DateTime(2026, 11, 4)), DayResult.none);
    expect(weekStart(today), DateTime(2026, 11, 2));
  });

  testWidgets('week strip counts this week and opens the month calendar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekStrip(name: 'B', sessions: sessions, today: today),
        ),
      ),
    );
    expect(find.text('6일 중 2일 완료'), findsOneWidget);

    await tester.tap(find.byKey(const Key('week-strip')));
    await tester.pumpAndSettle();
    expect(find.text('B님 검사 달력'), findsOneWidget);
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.text('완료 2일 · 중단 1일'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('month-day-5')));
    await tester.pumpAndSettle();
    expect(find.text('11월 5일 검사'), findsOneWidget);
    expect(find.textContaining('검사 중단'), findsWidgets);

    await tester.tap(find.byKey(const Key('month-prev')));
    await tester.pumpAndSettle();
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('완료 1일 · 중단 0일'), findsOneWidget);
  });
}
