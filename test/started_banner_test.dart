import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

Future<void> refresh(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('refresh')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('a new session shows a short start banner for staff', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('started-banner')), findsNothing);

    fixture.extraSessions[2] = [
      record(40, '2026-11-07T01:00:00Z', status: 'active', speed: null),
    ];
    await refresh(tester);
    expect(find.byKey(const Key('started-banner')), findsOneWidget);
    expect(find.text('Beta님이 검사를 시작했어요'), findsOneWidget);

    await tester.tap(find.byKey(const Key('started-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);

    // Same running session again: no repeat.
    await refresh(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('started-banner')), findsNothing);

    // When it ends, the result banner follows.
    fixture.extraSessions[2] = [
      record(40, '2026-11-07T01:00:00Z', speed: 1.15),
    ];
    await refresh(tester);
    expect(find.byKey(const Key('finished-banner')), findsOneWidget);
  });

  testWidgets('guardians never see the start banner', (tester) async {
    final fixture = CareFixture(role: 'guardian');
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();

    fixture.extraSessions[2] = [
      record(41, '2026-11-07T01:00:00Z', status: 'active', speed: null),
    ];
    fixture.extraSessions[1] = [
      record(42, '2026-11-07T01:00:00Z', status: 'active', speed: null),
    ];
    await refresh(tester);
    expect(find.byKey(const Key('started-banner')), findsNothing);
  });
}
