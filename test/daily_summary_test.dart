import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

Map<String, dynamic> note(int id, String text, DateTime at) => {
  'id': id,
  'text': text,
  'source': 'agent',
  'created_at': at.toUtc().toIso8601String(),
};

void main() {
  testWidgets('daily summary groups today per resident and opens one', (
    tester,
  ) async {
    final now = DateTime.now();
    final fixture = CareFixture();
    fixture.extraSessions[2] = [
      record(40, now.toUtc().toIso8601String()),
      record(41, now.toUtc().toIso8601String(), status: 'aborted'),
    ];
    fixture.dayNotes[2] = [
      note(1, '오늘 검사 중 다리가 아프다고 하심', now),
      note(2, '지난주 기록', now.subtract(const Duration(days: 8))),
    ];
    fixture.pending
      ..add({
        ...careRequest(5, 2, 'digest'),
        'created_at': now.toUtc().toIso8601String(),
      })
      ..add({
        ...careRequest(6, 2, 'urgent'),
        'created_at': now.toUtc().toIso8601String(),
      });

    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('daily-summary')));
    await tester.pumpAndSettle();

    expect(find.text('오늘의 관찰 요약'), findsOneWidget);
    expect(find.byKey(const ValueKey('digest-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('digest-1')), findsNothing);
    expect(find.text('검사 2회'), findsOneWidget);
    expect(find.text('중단 1회'), findsOneWidget);
    expect(find.text('관찰 1건'), findsOneWidget);
    expect(find.text('확인 대기 1건'), findsOneWidget); // urgent is left out
    expect(find.text('오늘 검사 중 다리가 아프다고 하심'), findsOneWidget);
    expect(find.text('지난주 기록'), findsNothing);
    expect(find.text('오늘 기록 없음: Alpha님'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('digest-open-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('digest-open-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);
  });

  testWidgets('digest requests do not pop an arrival banner', (tester) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    fixture.pending.add(careRequest(9, 1, 'digest'));
    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('arrival-banner')), findsNothing);
  });

  testWidgets('quiet day shows an empty summary', (tester) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('daily-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('digest-empty')), findsOneWidget);
  });
}
