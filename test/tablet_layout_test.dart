import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

void useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('staff on a landscape tablet see the list and a person side by side', (
    tester,
  ) async {
    useScreen(tester, const Size(1280, 800));
    final fixture = CareFixture()..pending.add(careRequest(1, 2, 'urgent'));
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.byKey(const Key('two-panes')), findsOneWidget);
    // The urgent request puts Beta first, so Beta is shown before any tap.
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);
    expect(find.byKey(const Key('back-to-list')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('resident-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('person-name-2')), findsNothing);
    // The list stays beside the person, so there is nothing to go back to.
    expect(find.byKey(const ValueKey('resident-2')), findsOneWidget);
    expect(find.byKey(const Key('back-to-list')), findsNothing);

    // The weekly report opens in the right pane and returns to the person.
    await tester.tap(find.byKey(const Key('open-weekly-report')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('back-to-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('resident-2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('back-to-list')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phones and portrait tablets keep the one-column layout', (
    tester,
  ) async {
    for (final size in const [Size(360, 740), Size(800, 1280)]) {
      useScreen(tester, size);
      await tester.pumpWidget(TemiApp(controller: CareFixture().auth()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('two-panes')), findsNothing, reason: '$size');
      expect(find.byKey(const ValueKey('person-name-1')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('guardians keep their single page on a tablet', (tester) async {
    useScreen(tester, const Size(1280, 800));
    final fixture = CareFixture(role: 'guardian', people: [person(1, 'Alpha')]);
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('two-panes')), findsNothing);
    expect(find.byKey(const ValueKey('person-name-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
