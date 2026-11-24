import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';
import 'package:temi_care/core/care_models.dart';
import 'package:temi_care/screens/test_calendar.dart';

import 'support/care_fixture.dart';

Map<String, dynamic> trial(
  int id,
  String condition, {
  int attempt = 1,
  String status = 'valid',
  String? reason,
  double? speed = 1.1,
  int? words,
  int? errors,
  String? transcript,
}) => {
  'id': id,
  'condition': condition,
  'attempt': attempt,
  'status': status,
  'invalid_reason': reason,
  'speed_mps': speed,
  'word_count': words,
  'error_count': errors,
  'transcript': transcript,
};

/// A test where the animals walk was repeated because too few words were heard.
final detail = {
  ...record(2, '2026-11-01T00:00:00Z', speed: null),
  'end_reason': null,
  'trials': [
    trial(13, 'countdown', words: 4, errors: 1, transcript: '100, 97, 93, 90'),
    trial(10, 'single', speed: 1.2),
    trial(12, 'animals', attempt: 2, words: 4, transcript: '사자, 호랑이, 뱀, 말'),
    trial(
      11,
      'animals',
      status: 'invalid',
      reason: 'task_not_engaged',
      words: 1,
      transcript: '사자',
    ),
  ],
};

void main() {
  test('session detail keeps test order and reads what the server counted', () {
    final parsed = SessionDetail.fromJson(detail);
    expect(parsed.ordered.map((t) => t.id), [10, 11, 12, 13]);
    final retried = parsed.ordered[1];
    expect(retried.valid, isFalse);
    expect(retried.reasonLabel, '말소리가 거의 들리지 않음');
    final countdown = parsed.ordered.last;
    expect((countdown.wordCount, countdown.errorCount), (4, 1));
    expect(countdown.transcript, '100, 97, 93, 90');
  });

  testWidgets('a test in the history opens and shows what was said', (
    tester,
  ) async {
    final fixture = CareFixture(role: 'guardian', people: [person(2, 'Beta')])
      ..sessionDetails[2] = detail;

    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('session-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-2')));
    await tester.pumpAndSettle();

    expect(find.text('Beta님 검사 내용'), findsOneWidget);
    expect(find.text('그냥 걷기'), findsOneWidget);
    expect(find.text('동물 이름 말하며 걷기'), findsOneWidget);
    expect(find.text('동물 이름 말하며 걷기 (2번째)'), findsOneWidget);
    expect(find.text('다시 걸음 · 말소리가 거의 들리지 않음'), findsOneWidget);
    expect(find.text('사자, 호랑이, 뱀, 말'), findsOneWidget);
    expect(find.text('말한 동물 4가지'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('trial-13')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('100, 97, 93, 90'), findsOneWidget);
    expect(find.text('말한 숫자 4개 · 틀린 셈 1번'), findsOneWidget);
    expect(fixture.calls.map((u) => u.path), contains('/api/residents/2/sessions/2'));
  });

  testWidgets('missing transcript and failed load are told apart', (
    tester,
  ) async {
    final fixture = CareFixture(role: 'guardian', people: [person(2, 'Beta')])
      ..sessionDetails[2] = {
        ...detail,
        'trials': [
          trial(20, 'animals'),
          trial(21, 'countdown', words: 0, errors: 0, transcript: ''),
        ],
      };

    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('session-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-2')));
    await tester.pumpAndSettle();
    expect(find.text('받아 적은 말이 없습니다.'), findsOneWidget);
    expect(find.text('말한 개수 측정값 없음'), findsOneWidget);
    expect(find.text('말소리가 들리지 않았습니다.'), findsOneWidget);

    // Session 1 has no detail in the fixture: the screen says so and offers a retry.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('session-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('session-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('session-retry')), findsOneWidget);
  });

  testWidgets('a test in the month calendar opens its details', (tester) async {
    final today = DateTime(2026, 11, 7);
    final opened = <int>[];
    final sessions = [
      SessionRecord(
        id: 7,
        startedAt: DateTime(2026, 11, 7, 10),
        status: 'completed',
        synthetic: true,
        speed: 1.1,
        animalsCost: null,
        countdownCost: null,
        invalidTrials: 0,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: MonthCalendarScreen(
          name: 'B',
          sessions: sessions,
          today: today,
          onOpenSession: (s) => opened.add(s.id),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('month-session-7')),
      200,
    );
    await tester.tap(find.byKey(const ValueKey('month-session-7')));
    expect(opened, [7]);
  });
}
