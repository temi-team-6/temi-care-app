import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

void main() {
  testWidgets('existing requests do not trigger the arrival banner', (
    tester,
  ) async {
    final fixture = CareFixture()..pending.add(careRequest(1, 2, 'normal'));
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('arrival-banner')), findsNothing);
  });

  testWidgets('a new request after refresh shows a banner that opens it', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();

    fixture.pending.add(careRequest(7, 2, 'urgent'));
    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const Key('arrival-banner')), findsOneWidget);
    expect(find.text('즉시 확인이 필요한 요청이 도착했어요'), findsOneWidget);

    await tester.tap(find.byKey(const Key('arrival-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);
  });

  testWidgets('the same request is announced only once', (tester) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    fixture.pending.add(careRequest(8, 1, 'normal'));
    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('새 확인 요청이 도착했어요'), findsOneWidget);

    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).first),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('arrival-banner')), findsNothing);
  });

  testWidgets('a banner does not carry over to the next login', (
    tester,
  ) async {
    final fixture = CareFixture();
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    fixture.pending.add(careRequest(10, 2, 'urgent'));
    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('arrival-banner')), findsOneWidget);

    await tester.tap(find.byKey(const Key('logout')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('arrival-banner')), findsNothing);
  });
}
