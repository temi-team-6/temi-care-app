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
  testWidgets('existing sessions do not trigger the finished banner', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('finished-banner')), findsNothing);
  });

  testWidgets('a session that ends shows a banner that opens the resident', (
    tester,
  ) async {
    final fixture = CareFixture();
    fixture.extraSessions[2] = [
      record(25, '2026-11-07T01:00:00Z', status: 'active', speed: null),
    ];
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('finished-banner')), findsNothing);

    fixture.extraSessions[2] = [
      record(25, '2026-11-07T01:00:00Z', speed: 1.15),
    ];
    await refresh(tester);
    expect(find.byKey(const Key('finished-banner')), findsOneWidget);
    expect(find.text('Beta님 오늘 검사가 끝났어요 · 1.15 m/s'), findsOneWidget);

    await tester.tap(find.byKey(const Key('finished-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);

    await refresh(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('finished-banner')), findsNothing);
  });

  testWidgets('an aborted session and a new request in one refresh', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();

    fixture.extraSessions[1] = [
      record(30, '2026-11-07T02:00:00Z', status: 'aborted', speed: null),
    ];
    await refresh(tester);
    expect(find.text('Alpha님 걷기 검사가 중단됐어요'), findsOneWidget);

    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();

    // Request and finished session together: the request banner wins.
    fixture.extraSessions[2] = [record(31, '2026-11-07T03:00:00Z')];
    fixture.pending.add(careRequest(9, 2, 'urgent'));
    await refresh(tester);
    expect(find.byKey(const Key('arrival-banner')), findsOneWidget);
    expect(find.byKey(const Key('finished-banner')), findsNothing);
  });
}
