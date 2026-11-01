import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:temi_care/app.dart';

import 'support/care_fixture.dart';

void main() {
  testWidgets('one guardian resident opens detailed records without a list', (
    tester,
  ) async {
    final fixture = CareFixture(role: 'guardian', people: [person(1, 'Alpha')]);
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-1')), findsOneWidget);
    expect(find.text('최근 검사 기록'), findsOneWidget);
    expect(find.text('시연용 가상 기록'), findsWidgets);
    expect(find.byKey(const Key('resident-search')), findsNothing);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
  });
  testWidgets('guardian can switch residents without mixing records', (
    tester,
  ) async {
    final fixture = CareFixture(role: 'guardian');
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta님').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('person-name-1')), findsNothing);
    expect(fixture.calls.any((uri) => uri.path == '/api/residents/2'), isTrue);
  });
  testWidgets('staff can filter, open a resident, return and search', (
    tester,
  ) async {
    final fixture = CareFixture()..pending.add(careRequest(1, 2, 'urgent'));
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('requests-filter')));
    await tester.tap(find.byKey(const Key('requests-filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('resident-1')), findsNothing);
    expect(find.byKey(const ValueKey('resident-2')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('resident-2')));
    await tester.tap(find.byKey(const ValueKey('resident-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-name-2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('back-to-list')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('resident-search')));
    await tester.enterText(
      find.byKey(const Key('resident-search')),
      'No match',
    );
    await tester.pumpAndSettle();
    expect(find.text('조건에 맞는 어르신이 없습니다'), findsOneWidget);
  });
  testWidgets('no linked guardian resident shows an empty state', (
    tester,
  ) async {
    await tester.pumpWidget(
      TemiApp(
        controller: CareFixture(role: 'guardian', people: []).auth(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('연결된 어르신이 없습니다'), findsOneWidget);
  });
  testWidgets('failed pending lookup is not shown as no pending requests', (
    tester,
  ) async {
    final fixture = CareFixture()..requestsStatus = 503;
    await tester.pumpWidget(TemiApp(controller: fixture.auth()));
    await tester.pumpAndSettle();
    expect(find.text('요청 정보 미확인'), findsNWidgets(2));
    expect(find.text('확인 요청 없음'), findsNothing);
  });
  testWidgets(
    'failed refresh clears the request filter instead of hiding residents',
    (tester) async {
      final fixture = CareFixture()..pending.add(careRequest(1, 2, 'normal'));
      await tester.pumpWidget(TemiApp(controller: fixture.auth()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('requests-filter')));
      await tester.tap(find.byKey(const Key('requests-filter')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('resident-1')), findsNothing);
      fixture.requestsStatus = 503;
      await tester.tap(find.byKey(const Key('refresh')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('resident-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('resident-2')), findsOneWidget);
      expect(find.text('요청 정보 미확인'), findsNWidgets(2));
    },
  );
  testWidgets('small mobile screen lays out without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(TemiApp(controller: CareFixture().auth()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Two residents' summaries must be visible together, without scrolling.
    expect(
      tester.getBottomRight(find.byKey(const ValueKey('resident-2'))).dy,
      lessThanOrEqualTo(740),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('resident-1')));
    await tester.tap(find.byKey(const ValueKey('resident-1')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
